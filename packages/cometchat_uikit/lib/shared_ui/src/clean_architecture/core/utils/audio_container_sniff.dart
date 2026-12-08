/// Recognises the containers browsers record voice notes in.
///
/// Chrome and Edge record Opus inside WebM, Firefox inside Ogg, and senders do
/// not always name the upload after what it holds — the React UI Kit names every
/// recording "voice-recording.wav". iOS can play neither container, so the kit
/// identifies them by their first bytes, never by name or extension.
library;

const List<int> _ebmlMagic = [0x1A, 0x45, 0xDF, 0xA3]; // WebM / Matroska
const List<int> _oggMagic = [0x4F, 0x67, 0x67, 0x53]; // "OggS"

/// Whether [head] — the first bytes of a file — starts a WebM or Ogg file.
/// Fewer than four bytes is never a match.
bool isWebmOrOggHeader(List<int> head) {
  if (head.length < 4) return false;
  return _startsWith(head, _ebmlMagic) || _startsWith(head, _oggMagic);
}

bool _startsWith(List<int> bytes, List<int> prefix) {
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}
