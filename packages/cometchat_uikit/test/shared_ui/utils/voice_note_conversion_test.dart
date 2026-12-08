/// Behaviour tests for the iOS voice-note conversion path —
/// `audio_container_sniff.dart` and `iosPlayableAudioPath` /
/// `convertedAudioPathFor` in `platform_file_utils_native.dart`.
///
/// Browser voice notes are Opus in WebM/Ogg (often uploaded as ".wav"), which
/// AVPlayer cannot open; the native side converts them to .m4a. These tests pin
/// the Dart half: what gets recognised, what gets downloaded, and what is
/// handed to the `convertToPlayableAudio` channel method. The HTTP probe runs
/// against a real loopback server so the Range request is exercised for real.
///
///   flutter test test/shared_ui/utils/voice_note_conversion_test.dart
library;

import 'dart:io';

import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/audio_container_sniff.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/download_cache_key.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/platform_utils/platform_file_utils.dart';
// The test-only seams exist in the native implementation alone, which the
// conditional export above resolves to on the test VM but not for the analyzer.
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/platform_utils/platform_file_utils_native.dart'
    show convertedAudioPathFor, remoteAudioIsWebmOrOgg;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_path_provider.dart';

const _webm = [0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x86, 0x81];
const _ogg = [0x4F, 0x67, 0x67, 0x53, 0x00, 0x02, 0x00, 0x00];
const _m4a = [0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70];
const _wav = [0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00];

/// flutter_test answers every request with 400; the base class builds a real
/// client, which is what the loopback server needs.
class _RealNetwork extends HttpOverrides {}

Future<T> _withRealNetwork<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealNetwork());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('cometchat_chat_uikit');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory root;
  late HttpServer server;
  final hits = <String, int>{};
  final rangeHeaders = <String, String?>{};

  String urlFor(String path) => 'http://127.0.0.1:${server.port}$path';

  setUpAll(() async {
    root = installFakePathProvider(prefix: 'cc_voice_note_conversion');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      hits[path] = (hits[path] ?? 0) + 1;
      rangeHeaders[path] = request.headers.value(HttpHeaders.rangeHeader);
      final response = request.response;
      final body = switch (path) {
        '/voice.webm' || '/no-range.webm' => [..._webm, ...List.filled(4096, 7)],
        '/voice.ogg' => [..._ogg, ...List.filled(4096, 7)],
        '/voice.m4a' => [..._m4a, ...List.filled(4096, 7)],
        _ => null,
      };
      if (body == null) {
        response.statusCode = HttpStatus.notFound;
      } else if (path != '/no-range.webm' &&
          rangeHeaders[path] == 'bytes=0-3') {
        response.statusCode = HttpStatus.partialContent;
        response.add(body.sublist(0, 4));
      } else {
        response.add(body);
      }
      await response.close();
    });
  });

  tearDownAll(() async {
    await server.close(force: true);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  setUp(() {
    hits.clear();
    rangeHeaders.clear();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  /// Records every `convertToPlayableAudio` call and answers with [reply].
  List<String> mockConverter({String? Function(String path)? reply}) {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'convertToPlayableAudio') return null;
      final path = (call.arguments as Map)['path'] as String;
      calls.add(path);
      return reply == null ? '$path.m4a' : reply(path);
    });
    return calls;
  }

  // -------------------------------------------------------------------------
  group('isWebmOrOggHeader', () {
    test('recognises WebM by its EBML magic', () {
      expect(isWebmOrOggHeader(_webm), isTrue);
    });

    test('recognises Ogg by "OggS"', () {
      expect(isWebmOrOggHeader(_ogg), isTrue);
    });

    test('leaves formats iOS already plays alone', () {
      expect(isWebmOrOggHeader(_m4a), isFalse);
      expect(isWebmOrOggHeader(_wav), isFalse);
    });

    test('needs all four bytes', () {
      expect(isWebmOrOggHeader(const []), isFalse);
      expect(isWebmOrOggHeader(_webm.sublist(0, 3)), isFalse);
    });
  });

  // -------------------------------------------------------------------------
  group('remoteAudioIsWebmOrOgg', () {
    test('asks for just the first four bytes', () async {
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg(urlFor('/voice.webm')),
        ),
        isTrue,
      );
      expect(rangeHeaders['/voice.webm'], 'bytes=0-3');
    });

    test('recognises an Ogg upload', () async {
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg(urlFor('/voice.ogg')),
        ),
        isTrue,
      );
    });

    test('an m4a is not flagged', () async {
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg(urlFor('/voice.m4a')),
        ),
        isFalse,
      );
    });

    test('still works when the server ignores Range', () async {
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg(urlFor('/no-range.webm')),
        ),
        isTrue,
      );
    });

    test('an error status is "no", not an exception', () async {
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg(urlFor('/expired')),
        ),
        isFalse,
      );
    });

    test('an unreachable host is "no", not an exception', () async {
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = closed.port;
      await closed.close();
      expect(
        await _withRealNetwork(
          () => remoteAudioIsWebmOrOgg('http://127.0.0.1:$port/voice.webm'),
        ),
        isFalse,
      );
    });
  });

  // -------------------------------------------------------------------------
  group('convertedAudioPathFor', () {
    test('a local file goes straight to the converter', () async {
      final calls = mockConverter();
      final file = File('${root.path}/local-voice.wav')
        ..writeAsBytesSync(_webm);
      addTearDown(file.deleteSync);

      final result = await convertedAudioPathFor(
        localPath: file.path,
        url: urlFor('/voice.webm'),
        downloadName: '1_voice.webm',
      );

      expect(calls, [file.path]);
      expect(result, '${file.path}.m4a');
      expect(hits, isEmpty, reason: 'a file on disk needs no network');
    });

    test('a WebM url is downloaded into its bucket, then converted', () async {
      final calls = mockConverter();
      final url = urlFor('/voice.webm');
      final bucket = Directory(
        '${root.path}/${DownloadCacheKey.bucketFor(url)}',
      );
      addTearDown(() {
        if (bucket.existsSync()) bucket.deleteSync(recursive: true);
      });

      final result = await _withRealNetwork(
        () => convertedAudioPathFor(url: url, downloadName: '2_voice.webm'),
      );

      final downloaded = '${bucket.path}/2_voice.webm';
      expect(File(downloaded).readAsBytesSync().take(4), _webm.take(4));
      expect(calls, [downloaded]);
      expect(result, '$downloaded.m4a');
    });

    test('an m4a url is neither downloaded nor converted', () async {
      final calls = mockConverter();
      final url = urlFor('/voice.m4a');

      final result = await _withRealNetwork(
        () => convertedAudioPathFor(url: url, downloadName: '3_voice.m4a'),
      );

      expect(result, isNull);
      expect(calls, isEmpty);
      expect(hits['/voice.m4a'], 1, reason: 'only the 4-byte probe');
      expect(
        Directory('${root.path}/${DownloadCacheKey.bucketFor(url)}')
            .existsSync(),
        isFalse,
      );
    });

    test('an already-downloaded voice note skips the network', () async {
      final calls = mockConverter();
      final url = urlFor('/voice.webm');
      final bucket = Directory(
        '${root.path}/${DownloadCacheKey.bucketFor(url)}',
      )..createSync(recursive: true);
      addTearDown(() => bucket.deleteSync(recursive: true));
      final cached = File('${bucket.path}/4_voice.webm')
        ..writeAsBytesSync(_webm);

      final result = await _withRealNetwork(
        () => convertedAudioPathFor(url: url, downloadName: '4_voice.webm'),
      );

      expect(hits, isEmpty);
      expect(calls, [cached.path]);
      expect(result, '${cached.path}.m4a');
    });

    test('the converter saying "already playable" is passed through', () async {
      final calls = mockConverter(reply: (_) => null);
      final file = File('${root.path}/own-recording.m4a')
        ..writeAsBytesSync(_m4a);
      addTearDown(file.deleteSync);

      expect(
        await convertedAudioPathFor(
          localPath: file.path,
          downloadName: '5_own-recording.m4a',
        ),
        isNull,
      );
      expect(calls, [file.path]);
    });

    test('a converter failure falls back to the original', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'boom');
      });
      final file = File('${root.path}/broken.wav')..writeAsBytesSync(_webm);
      addTearDown(file.deleteSync);

      expect(
        await convertedAudioPathFor(
          localPath: file.path,
          downloadName: '6_broken.wav',
        ),
        isNull,
      );
    });

    test('nothing to work with is a quiet null', () async {
      final calls = mockConverter();
      expect(await convertedAudioPathFor(downloadName: '7_x'), isNull);
      expect(await convertedAudioPathFor(url: '', downloadName: '7_x'), isNull);
      expect(calls, isEmpty);
    });
  });

  // -------------------------------------------------------------------------
  test('iosPlayableAudioPath does nothing off iOS', () async {
    // The test host is not iOS: Android and desktop play WebM/Ogg natively.
    final calls = mockConverter();
    final file = File('${root.path}/not-ios.wav')..writeAsBytesSync(_webm);
    addTearDown(file.deleteSync);

    expect(
      await iosPlayableAudioPath(
        localPath: file.path,
        url: urlFor('/voice.webm'),
        downloadName: '8_not-ios.wav',
      ),
      isNull,
    );
    expect(calls, isEmpty);
    expect(hits, isEmpty);
  });
}
