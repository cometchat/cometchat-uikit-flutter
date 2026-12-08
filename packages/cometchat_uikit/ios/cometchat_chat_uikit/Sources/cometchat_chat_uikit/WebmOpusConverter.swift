import AVFoundation
import Foundation

/// Makes Opus voice notes recorded in a browser playable on iOS.
///
/// Browsers record voice notes as Opus inside WebM (Chrome, Edge) or Ogg
/// (Firefox), and some senders upload them under a misleading name — the React
/// UI Kit names every recording "voice-recording.wav". AVFoundation ships an
/// Opus decoder (iOS 11+) but no WebM or Ogg demuxer, so AVPlayer and
/// AVAudioFile both refuse these files. This pulls the Opus packets out of the
/// container, decodes them with AudioToolbox and re-encodes them as AAC in an
/// .m4a that the rest of the kit can play and draw a waveform for.
///
/// Apple frameworks only — no third-party code.
enum WebmOpusConverter {
    /// Serialises conversions, so playback and waveform extraction asking for
    /// the same file at the same time do not both write it.
    private static let queue = DispatchQueue(label: "com.cometchat.uikit.opus-converter")

    /// Opus always decodes at 48 kHz (RFC 7845 §5.1).
    private static let opusSampleRate: Double = 48000

    /// Returns a playable .m4a for an Opus-in-WebM/Ogg file at `path`,
    /// converting it on first use and reusing the cached copy after that.
    /// Returns nil when the file is not WebM/Ogg (play it as it is) or could
    /// not be converted. Blocking — call it off the main thread.
    static func convertIfNeeded(_ path: String) -> String? {
        queue.sync { convertLocked(path) }
    }

    // MARK: - Conversion

    private enum Container { case webm, ogg }

    private struct OpusStream {
        var channels = 1
        var preSkip = 0
        var packets: [Data] = []
    }

    private enum ConversionError: Error {
        case malformed(String)
        case unsupported(String)
        case decoderUnavailable
        case nothingDecoded
    }

    private static func convertLocked(_ path: String) -> String? {
        guard let container = sniff(path) else { return nil }

        let fileManager = FileManager.default
        let sourceDir = (path as NSString).deletingLastPathComponent
        let outputDir = fileManager.isWritableFile(atPath: sourceDir) ? sourceDir : NSTemporaryDirectory()
        let outputName = (path as NSString).lastPathComponent + ".m4a"
        let output = (outputDir as NSString).appendingPathComponent(outputName)
        if fileManager.fileExists(atPath: output) { return output }

        // Encode into a side file and move it into place once complete, so a
        // half-written .m4a is never mistaken for a finished conversion.
        let partial = (outputDir as NSString).appendingPathComponent(outputName + ".partial.m4a")
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            let stream = try container == .webm ? parseWebM(data) : parseOgg(data)
            try? fileManager.removeItem(atPath: partial)
            try decode(stream, to: URL(fileURLWithPath: partial))
            try fileManager.moveItem(atPath: partial, toPath: output)
            return output
        } catch {
            try? fileManager.removeItem(atPath: partial)
            NSLog("[CometChatUIKit] Could not convert Opus voice note at \(path): \(error)")
            return nil
        }
    }

    /// Identifies the container by its magic bytes, never by file name.
    private static func sniff(_ path: String) -> Container? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { handle.closeFile() }
        let head = [UInt8](handle.readData(ofLength: 4))
        if head == [0x1A, 0x45, 0xDF, 0xA3] { return .webm } // EBML header
        if head == [0x4F, 0x67, 0x67, 0x53] { return .ogg } // "OggS"
        return nil
    }

    // MARK: - WebM (Matroska) demuxing

    /// Collects the Opus packets of the first A_OPUS track.
    ///
    /// MediaRecorder streams its output, so Segment and Cluster carry the
    /// "unknown size" marker and there is no Duration element. The parser
    /// therefore walks the file linearly: it steps into the container
    /// elements it cares about and skips everything else by size.
    private static func parseWebM(_ data: Data) throws -> OpusStream {
        let bytes = [UInt8](data)
        var stream = OpusStream()
        var opusTrack: UInt64?
        var entryTrackNumber: UInt64?
        var entryIsOpus = false
        var offset = 0

        // Segment, Cluster, BlockGroup, Tracks, TrackEntry.
        let containers: Set<UInt64> = [0x1853_8067, 0x1F43_B675, 0xA0, 0x1654_AE6B, 0xAE]

        while offset < bytes.count {
            guard let id = readVarInt(bytes, &offset, keepMarker: true, maxLength: 4),
                  let size = readVarInt(bytes, &offset, keepMarker: false, maxLength: 8)
            else { break }

            if containers.contains(id.value) {
                if id.value == 0xAE {
                    entryTrackNumber = nil
                    entryIsOpus = false
                }
                continue
            }
            // Unknown sizes are only legal on containers.
            guard !size.isUnknownSize, size.value <= UInt64(bytes.count - offset) else { break }
            let body = offset..<(offset + Int(size.value))
            offset = body.upperBound

            switch id.value {
            case 0xD7: // TrackNumber
                let number = bytes[body].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
                entryTrackNumber = number
                if entryIsOpus, opusTrack == nil { opusTrack = number }
            case 0x86: // CodecID
                if String(bytes: bytes[body], encoding: .ascii) == "A_OPUS" {
                    entryIsOpus = true
                    if opusTrack == nil { opusTrack = entryTrackNumber }
                }
            case 0x63A2: // CodecPrivate — the OpusHead
                if entryIsOpus { try applyOpusHead(Array(bytes[body]), to: &stream) }
            case 0xA3, 0xA1: // SimpleBlock, Block
                var cursor = body.lowerBound
                guard let track = readVarInt(bytes, &cursor, keepMarker: false, maxLength: 8),
                      cursor + 3 <= body.upperBound
                else { continue }
                let flags = bytes[cursor + 2]
                cursor += 3 // 16-bit relative timecode, then flags
                // Lacing (several frames per block) is never used by
                // MediaRecorder for audio; skip such blocks rather than guess.
                guard flags & 0x06 == 0, track.value == opusTrack, cursor < body.upperBound else { continue }
                stream.packets.append(Data(bytes[cursor..<body.upperBound]))
            default:
                break
            }
        }

        guard opusTrack != nil else { throw ConversionError.malformed("no A_OPUS track") }
        return stream
    }

    private struct VarInt {
        let value: UInt64
        let isUnknownSize: Bool
    }

    /// Reads an EBML variable-length integer. Element IDs keep their length
    /// marker bit; sizes drop it, and an all-ones size means "unknown".
    private static func readVarInt(
        _ bytes: [UInt8], _ offset: inout Int, keepMarker: Bool, maxLength: Int
    ) -> VarInt? {
        guard offset < bytes.count else { return nil }
        let first = bytes[offset]
        guard first != 0 else { return nil }
        let length = first.leadingZeroBitCount + 1
        guard length <= maxLength, offset + length <= bytes.count else { return nil }

        let mask: UInt8 = keepMarker ? 0xFF : (0xFF >> length)
        var value = UInt64(first & mask)
        var allOnes = (first & (0xFF >> length)) == (0xFF >> length)
        for index in 1..<length {
            let byte = bytes[offset + index]
            value = (value << 8) | UInt64(byte)
            if byte != 0xFF { allOnes = false }
        }
        offset += length
        return VarInt(value: value, isUnknownSize: !keepMarker && allOnes)
    }

    // MARK: - Ogg demuxing

    /// Collects the packets of the first Opus logical stream (RFC 7845):
    /// OpusHead, then OpusTags, then audio. Packets are reassembled from page
    /// segments and may span pages.
    private static func parseOgg(_ data: Data) throws -> OpusStream {
        let bytes = [UInt8](data)
        var stream = OpusStream()
        var serial: UInt32?
        var sawTags = false
        var packet: [UInt8] = []
        var offset = 0

        pages: while offset + 27 <= bytes.count {
            guard bytes[offset..<(offset + 4)].elementsEqual([0x4F, 0x67, 0x67, 0x53]) else {
                throw ConversionError.malformed("lost Ogg page sync at \(offset)")
            }
            let pageSerial = (14..<18).reversed().reduce(UInt32(0)) { ($0 << 8) | UInt32(bytes[offset + $1]) }
            let segmentCount = Int(bytes[offset + 26])
            let lacing = (offset + 27)..<(offset + 27 + segmentCount)
            guard lacing.upperBound <= bytes.count else { break }
            var cursor = lacing.upperBound
            let isOurs = serial == nil || serial == pageSerial

            for index in lacing {
                let length = Int(bytes[index])
                guard cursor + length <= bytes.count else { break pages }
                if isOurs { packet.append(contentsOf: bytes[cursor..<(cursor + length)]) }
                cursor += length
                // A lacing value under 255 ends the packet.
                guard length < 255, isOurs else { continue }
                defer { packet.removeAll(keepingCapacity: true) }

                if serial == nil {
                    // Not ours until a stream opens with an OpusHead.
                    if packet.starts(with: Array("OpusHead".utf8)) {
                        try applyOpusHead(packet, to: &stream)
                        serial = pageSerial
                    }
                } else if !sawTags {
                    sawTags = true // OpusTags — metadata only
                } else if !packet.isEmpty {
                    stream.packets.append(Data(packet))
                }
            }
            offset = cursor
        }

        guard serial != nil else { throw ConversionError.malformed("no Opus stream") }
        return stream
    }

    // MARK: - Opus decoding

    private static func applyOpusHead(_ head: [UInt8], to stream: inout OpusStream) throws {
        guard head.count >= 19, head.starts(with: Array("OpusHead".utf8)) else {
            throw ConversionError.malformed("bad OpusHead")
        }
        stream.channels = Int(head[9])
        stream.preSkip = Int(head[10]) | Int(head[11]) << 8
    }

    /// Samples per channel at 48 kHz in one Opus packet, from its TOC byte
    /// (RFC 6716 §3.1). 0 for a packet too short to read.
    private static func frameCount(of packet: Data) -> Int {
        guard let toc = packet.first else { return 0 }
        let config = Int(toc >> 3)
        let tenthsOfMs: Int
        switch config {
        case 0...11: tenthsOfMs = [100, 200, 400, 600][config % 4] // SILK
        case 12...15: tenthsOfMs = [100, 200][config % 2] // Hybrid
        default: tenthsOfMs = [25, 50, 100, 200][config % 4] // CELT
        }
        let framesInPacket: Int
        switch toc & 0x03 {
        case 0: framesInPacket = 1
        case 1, 2: framesInPacket = 2
        default: framesInPacket = packet.count > 1 ? Int(packet[packet.startIndex + 1] & 0x3F) : 0
        }
        return tenthsOfMs * 48 / 10 * framesInPacket
    }

    private static func decode(_ stream: OpusStream, to output: URL) throws {
        guard (1...2).contains(stream.channels) else {
            throw ConversionError.unsupported("\(stream.channels) channels")
        }
        let channels = AVAudioChannelCount(stream.channels)
        guard let pcmFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: opusSampleRate,
            channels: channels, interleaved: false),
              // 120 ms, the longest an Opus packet can be.
              let pcm = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: 5760)
        else { throw ConversionError.decoderUnavailable }

        let file = try AVAudioFile(
            forWriting: output,
            settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: opusSampleRate,
                AVNumberOfChannelsKey: channels,
                AVEncoderBitRateKey: 64000 * Int(channels),
            ],
            commonFormat: .pcmFormatFloat32,
            interleaved: false)

        // The decoder takes a fixed frames-per-packet and rejects packets of
        // any other duration (kAudioCodecBadDataError), so decode each run of
        // equal-duration packets with its own converter. Recorders keep one
        // packet duration for a whole recording, so this is normally one run.
        var samplesToSkip = stream.preSkip
        var samplesWritten = 0
        var runStart = 0
        while runStart < stream.packets.count {
            let frames = frameCount(of: stream.packets[runStart])
            var runEnd = runStart + 1
            while runEnd < stream.packets.count, frameCount(of: stream.packets[runEnd]) == frames {
                runEnd += 1
            }
            if frames > 0, frames <= Int(pcm.frameCapacity) {
                try decodeRun(
                    stream.packets[runStart..<runEnd], framesPerPacket: frames, channels: channels,
                    into: pcm, file: file, samplesToSkip: &samplesToSkip, samplesWritten: &samplesWritten)
            }
            runStart = runEnd
        }

        guard samplesWritten > 0 else { throw ConversionError.nothingDecoded }
    }

    private static func decodeRun(
        _ packets: ArraySlice<Data>, framesPerPacket: Int, channels: AVAudioChannelCount,
        into pcm: AVAudioPCMBuffer, file: AVAudioFile,
        samplesToSkip: inout Int, samplesWritten: inout Int
    ) throws {
        var description = AudioStreamBasicDescription(
            mSampleRate: opusSampleRate, mFormatID: kAudioFormatOpus, mFormatFlags: 0,
            mBytesPerPacket: 0, mFramesPerPacket: UInt32(framesPerPacket), mBytesPerFrame: 0,
            mChannelsPerFrame: channels, mBitsPerChannel: 0, mReserved: 0)
        guard let opusFormat = AVAudioFormat(streamDescription: &description),
              let converter = AVAudioConverter(from: opusFormat, to: pcm.format)
        else { throw ConversionError.decoderUnavailable }

        let maxPacketSize = packets.map(\.count).max() ?? 0
        var next = packets.startIndex

        while true {
            pcm.frameLength = 0
            var error: NSError?
            let status = converter.convert(to: pcm, error: &error) { _, inputStatus in
                // Skip empty packets: there is nothing to copy and no base address.
                while next < packets.endIndex, packets[next].isEmpty { next += 1 }
                guard next < packets.endIndex else {
                    inputStatus.pointee = .endOfStream
                    return nil
                }
                let packet = packets[next]
                next += 1
                let buffer = AVAudioCompressedBuffer(
                    format: opusFormat, packetCapacity: 1, maximumPacketSize: maxPacketSize)
                packet.withUnsafeBytes { buffer.data.copyMemory(from: $0.baseAddress!, byteCount: packet.count) }
                buffer.packetDescriptions?.pointee = AudioStreamPacketDescription(
                    mStartOffset: 0, mVariableFramesInPacket: 0, mDataByteSize: UInt32(packet.count))
                buffer.packetCount = 1
                buffer.byteLength = UInt32(packet.count)
                inputStatus.pointee = .haveData
                return buffer
            }
            if status == .error { throw error ?? ConversionError.nothingDecoded }

            var frames = Int(pcm.frameLength)
            if frames > 0, samplesToSkip > 0 {
                // Drop the encoder's pre-skip (priming) samples from the start.
                let drop = min(samplesToSkip, frames)
                samplesToSkip -= drop
                frames -= drop
                if frames > 0, let channelData = pcm.floatChannelData {
                    for channel in 0..<Int(channels) {
                        let samples = channelData[channel]
                        memmove(samples, samples + drop, frames * MemoryLayout<Float>.size)
                    }
                }
                pcm.frameLength = AVAudioFrameCount(frames)
            }
            if frames > 0 {
                try file.write(from: pcm)
                samplesWritten += frames
            }
            if status == .endOfStream { break }
        }
    }
}
