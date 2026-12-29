import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/listening/cache.dart';
import 'package:wenku8_flutter/listening/controller.dart';
import 'package:wenku8_flutter/listening/edge_tts.dart';
import 'package:wenku8_flutter/listening/models.dart';
import 'package:wenku8_flutter/listening/store.dart';
import 'package:wenku8_flutter/reading_moments.dart';

class _FakeNovelRepository extends Fake implements NovelRepository {
  _FakeNovelRepository(this.contents);

  final Map<int, String> contents;

  @override
  Future<String> chapterContent(int id, NovelChapter chapter) async =>
      contents[chapter.id] ?? '';
}

class _FakeSpeechAudioSource implements SpeechAudioSource {
  _FakeSpeechAudioSource({required this.audioFile, this.onPrepare});

  final File audioFile;
  Future<File> Function(
    SpeechSegment segment,
    SpeechVoice voice,
    SpeechCancellation cancellation,
    int callCount,
  )?
  onPrepare;

  int prepareCalls = 0;
  final List<SpeechVoice> requestedVoices = [];
  final List<String> invalidatedPaths = [];

  @override
  Future<File> prepare(
    SpeechSegment segment,
    SpeechVoice voice,
    SpeechCancellation cancellation,
  ) async {
    cancellation.check();
    final call = ++prepareCalls;
    requestedVoices.add(voice);
    if (onPrepare != null) {
      return onPrepare!(segment, voice, cancellation, call);
    }
    return audioFile;
  }

  @override
  Future<List<SpeechVoice>> offlineVoices() async => const [_systemVoice];

  @override
  Future<List<SpeechVoice>> onlineVoices() async => const [defaultEdgeVoice];

  @override
  void protect(File file) {}

  @override
  void unprotect(File file) {}

  @override
  Future<void> invalidate(File file) async {
    invalidatedPaths.add(file.path);
  }

  @override
  Future<void> trim() async {}
}

class _FakeAudioOutput implements ListeningAudioOutput {
  _FakeAudioOutput({this.onPlay});

  final Future<void> Function()? onPlay;
  static const Duration _loadDuration = Duration(seconds: 5);

  final _positions = StreamController<Duration>.broadcast();
  final _completions = StreamController<void>.broadcast();

  int loadCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  int suspendCalls = 0;

  @override
  Stream<Duration> get positions => _positions.stream;

  @override
  Stream<void> get completions => _completions.stream;

  void emitPosition(Duration position) => _positions.add(position);

  void emitPositionError(Object error) => _positions.addError(error);

  @override
  Future<Duration?> load(File file, Duration position) async {
    loadCalls++;
    return _loadDuration;
  }

  @override
  Future<void> play() async {
    playCalls++;
    if (onPlay != null) await onPlay!();
  }

  @override
  Future<void> suspend() async {
    suspendCalls++;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    await _positions.close();
    await _completions.close();
  }
}

const _systemVoice = SpeechVoice(
  id: 'cmn-cn-x-ccc-local',
  label: '系统中文语音',
  locale: 'zh-CN',
  source: ListeningSource.system,
  engine: 'com.example.tts',
  offline: true,
);

const _customVoice = SpeechVoice(
  id: 'custom-voice-1',
  label: '自建中文语音',
  locale: 'zh-CN',
  source: ListeningSource.custom,
  engine: 'custom-ns-1',
);

Novel _novel(String content) => Novel(
  id: 9001,
  title: '听书失败测试',
  author: '测试作者',
  genre: '测试',
  summary: '听书失败测试',
  colors: const [Color(0xFF1F2937), Color(0xFF4B5563)],
  chapters: [NovelChapter('第一章', content, id: 1)],
);

Future<ListeningStore> _makeStore(SpeechVoice voice) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final store = ListeningStore(prefs);
  await store.saveVoice(voice);
  return store;
}

Future<void> _settleMicrotasks([int ticks = 8]) async {
  for (var i = 0; i < ticks; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File audioFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('listening_failure_test_');
    audioFile = File('${tempDir.path}/sample.mp3');
    await audioFile.writeAsBytes([0x49, 0x44, 0x33, ...List.filled(128, 1)]);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SpeechAudioCache.system, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ListeningController failure stop across sources', () {
    for (final entry in <({String name, SpeechVoice voice})>[
      (name: 'edge', voice: defaultEdgeVoice),
      (name: 'system', voice: _systemVoice),
      (name: 'custom', voice: _customVoice),
    ]) {
      test(
        '${entry.name}: prepare failure enters failed and stops playback',
        () async {
          final store = await _makeStore(entry.voice);
          final output = _FakeAudioOutput();
          final audio = _FakeSpeechAudioSource(
            audioFile: audioFile,
            onPrepare: (_, _, _, _) async {
              throw const SpeechFailure(
                '音源暂不可用',
                kind: SpeechFailureKind.unavailable,
              );
            },
          );
          final controller = ListeningController(
            repository: _FakeNovelRepository({1: '第一段测试文本。'}),
            audio: audio,
            store: store,
            outputFactory: (_) async => output,
          );
          addTearDown(controller.dispose);

          await controller.start(_novel('第一段测试文本。'), chapter: 0);
          await _settleMicrotasks();

          final state = controller.snapshot.value;
          expect(state.phase, ListeningPhase.failed);
          expect(state.playing, isFalse);
          expect(state.requestingPlayback, isFalse);
          expect(state.error, '音源暂不可用');
          expect(audio.requestedVoices.single.source, entry.voice.source);
          expect(output.playCalls, 0);
        },
      );
    }

    test(
      'system source maps MethodChannel PlatformException to failed state',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SpeechAudioCache.system, (call) async {
              if (call.method == 'voices') {
                return [
                  {
                    'id': _systemVoice.id,
                    'name': _systemVoice.label,
                    'locale': _systemVoice.locale,
                    'networkRequired': false,
                    'quality': 400,
                  },
                ];
              }
              if (call.method == 'synthesize') {
                throw PlatformException(
                  code: 'TTS_UNAVAILABLE',
                  message: '系统语音引擎不可用',
                );
              }
              return null;
            });

        final cache = SpeechAudioCache(
          Directory('${tempDir.path}/system-cache'),
          EdgeSpeechClient(),
        );
        final store = await _makeStore(_systemVoice);
        final output = _FakeAudioOutput();
        final controller = ListeningController(
          repository: _FakeNovelRepository({1: '系统语音测试段落。'}),
          audio: cache,
          store: store,
          outputFactory: (_) async => output,
        );
        addTearDown(controller.dispose);

        await controller.start(_novel('系统语音测试段落。'), chapter: 0);
        await _settleMicrotasks();

        final state = controller.snapshot.value;
        expect(state.phase, ListeningPhase.failed);
        expect(state.playing, isFalse);
        expect(state.requestingPlayback, isFalse);
        expect(state.error, '系统语音引擎不可用');
        expect(output.playCalls, 0);
      },
    );

    test('play() failure enters failed state and calls pause()', () async {
      final store = await _makeStore(defaultEdgeVoice);
      final output = _FakeAudioOutput(
        onPlay: () async {
          throw const SpeechFailure('播放启动失败');
        },
      );
      final audio = _FakeSpeechAudioSource(audioFile: audioFile);
      final controller = ListeningController(
        repository: _FakeNovelRepository({1: '可准备但播放失败的段落。'}),
        audio: audio,
        store: store,
        outputFactory: (_) async => output,
      );
      addTearDown(controller.dispose);

      await controller.start(_novel('可准备但播放失败的段落。'), chapter: 0);
      await _settleMicrotasks();

      final state = controller.snapshot.value;
      expect(state.phase, ListeningPhase.failed);
      expect(state.playing, isFalse);
      expect(state.requestingPlayback, isFalse);
      expect(state.error, '播放启动失败');
      expect(output.playCalls, 1);
      expect(output.pauseCalls, 1);
    });

    test(
      'position stream error while playing enters failed and calls pause()',
      () async {
        final store = await _makeStore(defaultEdgeVoice);
        final output = _FakeAudioOutput();
        final audio = _FakeSpeechAudioSource(audioFile: audioFile);
        final controller = ListeningController(
          repository: _FakeNovelRepository({1: '播放中流出错的段落。'}),
          audio: audio,
          store: store,
          outputFactory: (_) async => output,
        );
        addTearDown(controller.dispose);

        await controller.start(_novel('播放中流出错的段落。'), chapter: 0);
        await _settleMicrotasks();
        expect(controller.snapshot.value.phase, ListeningPhase.playing);

        output.emitPositionError(const SpeechFailure('解码流中断'));
        await _settleMicrotasks();

        final state = controller.snapshot.value;
        expect(state.phase, ListeningPhase.failed);
        expect(state.playing, isFalse);
        expect(state.requestingPlayback, isFalse);
        expect(state.error, '解码流中断');
        expect(output.pauseCalls, 1);
      },
    );

    test(
      'pause() called after failure keeps failed/stopped playback semantics',
      () async {
        final store = await _makeStore(defaultEdgeVoice);
        final output = _FakeAudioOutput(
          onPlay: () async {
            throw const SpeechFailure('播放失败');
          },
        );
        final audio = _FakeSpeechAudioSource(audioFile: audioFile);
        final controller = ListeningController(
          repository: _FakeNovelRepository({1: '失败后调用暂停的段落。'}),
          audio: audio,
          store: store,
          outputFactory: (_) async => output,
        );
        addTearDown(controller.dispose);

        await controller.start(_novel('失败后调用暂停的段落。'), chapter: 0);
        await _settleMicrotasks();
        expect(controller.snapshot.value.phase, ListeningPhase.failed);
        expect(output.pauseCalls, 1);

        await controller.pause();
        await _settleMicrotasks();

        expect(controller.snapshot.value.phase, ListeningPhase.paused);
        expect(controller.snapshot.value.playing, isFalse);
        expect(controller.snapshot.value.requestingPlayback, isFalse);
        expect(output.pauseCalls, 2);
      },
    );

    test('three consecutive recoverable failures stop playback', () async {
      final store = await _makeStore(defaultEdgeVoice);
      final output = _FakeAudioOutput();
      const text =
          '第一段内容足够长用于测试。\n\n第二段内容足够长用于测试。\n\n第三段内容足够长用于测试。\n\n第四段内容足够长用于测试。';
      final audio = _FakeSpeechAudioSource(
        audioFile: audioFile,
        onPrepare: (_, _, _, _) async {
          throw const SpeechFailure(
            '单段语音准备超时',
            kind: SpeechFailureKind.timeout,
          );
        },
      );
      final controller = ListeningController(
        repository: _FakeNovelRepository({1: text}),
        audio: audio,
        store: store,
        outputFactory: (_) async => output,
      );
      addTearDown(controller.dispose);

      await controller.start(_novel(text), chapter: 0);
      await _settleMicrotasks();

      final state = controller.snapshot.value;
      expect(audio.prepareCalls, 3);
      expect(state.phase, ListeningPhase.failed);
      expect(state.playing, isFalse);
      expect(state.requestingPlayback, isFalse);
      expect(state.skippedSegments, 2);
      expect(state.error, contains('连续三段语音准备失败'));
      expect(output.playCalls, 0);
    });
  });

  group('VerifiedReadingSession playback timer stop', () {
    test(
      'playing: false flushes confirmed duration and stops accumulating',
      () async {
        var wall = DateTime(2026, 12, 29, 10, 0, 0);
        var elapsed = Duration.zero;
        final store = ReadingMomentsStore();
        addTearDown(store.dispose);

        final session = VerifiedReadingSession(
          store: store,
          bookId: 9001,
          now: () => wall,
          elapsed: () => elapsed,
        );
        addTearDown(session.dispose);
        session.setActive(true);

        // Baseline at 0s -> advance 2s -> advance 4s: 4s confirmed in pending buffer.
        session.playbackProgress(
          segment: 'seg-1',
          position: Duration.zero,
          playing: true,
        );
        wall = wall.add(const Duration(seconds: 2));
        elapsed += const Duration(seconds: 2);
        session.playbackProgress(
          segment: 'seg-1',
          position: const Duration(seconds: 2),
          playing: true,
        );
        wall = wall.add(const Duration(seconds: 2));
        elapsed += const Duration(seconds: 2);
        session.playbackProgress(
          segment: 'seg-1',
          position: const Duration(seconds: 4),
          playing: true,
        );

        // Before playing: false, confirmed duration is still buffered (< 30s).
        expect(store.verifiedTotalSeconds, 0);

        // Transition to not playing flushes the confirmed 4 seconds immediately.
        wall = wall.add(const Duration(seconds: 3));
        elapsed += const Duration(seconds: 3);
        session.playbackProgress(
          segment: 'seg-1',
          position: const Duration(seconds: 7),
          playing: false,
        );
        await session.settled;
        expect(store.verifiedTotalSeconds, 4);

        // Further callbacks while not playing must not accumulate anything.
        wall = wall.add(const Duration(seconds: 10));
        elapsed += const Duration(seconds: 10);
        session.playbackProgress(
          segment: 'seg-1',
          position: const Duration(seconds: 17),
          playing: false,
        );
        await session.settled;
        expect(store.verifiedTotalSeconds, 4);

        // Restarting playback re-establishes a new anchor without crediting the gap.
        session.playbackProgress(
          segment: 'seg-1',
          position: const Duration(seconds: 17),
          playing: true,
        );
        await session.settled;
        expect(store.verifiedTotalSeconds, 4);
      },
    );

    test(
      'controller failure gates VerifiedReadingSession to flush and stop',
      () async {
        var wall = DateTime(2026, 12, 29, 10, 30, 0);
        var elapsed = Duration.zero;
        final moments = ReadingMomentsStore();
        addTearDown(moments.dispose);
        final session = VerifiedReadingSession(
          store: moments,
          bookId: 9001,
          now: () => wall,
          elapsed: () => elapsed,
        );
        addTearDown(session.dispose);
        session.setActive(true);

        final store = await _makeStore(defaultEdgeVoice);
        final output = _FakeAudioOutput();
        final audio = _FakeSpeechAudioSource(audioFile: audioFile);
        final controller = ListeningController(
          repository: _FakeNovelRepository({1: '联动计时的测试段落。'}),
          audio: audio,
          store: store,
          outputFactory: (_) async => output,
        );
        addTearDown(controller.dispose);

        void syncPlayback() {
          final state = controller.snapshot.value;
          final segment = state.current;
          if (segment == null) return;
          session.playbackProgress(
            segment: segment,
            position: controller.progress.value.position,
            playing: state.playing,
            speed: state.speed,
          );
        }

        controller.snapshot.addListener(syncPlayback);
        controller.progress.addListener(syncPlayback);
        addTearDown(() {
          controller.snapshot.removeListener(syncPlayback);
          controller.progress.removeListener(syncPlayback);
        });

        await controller.start(_novel('联动计时的测试段落。'), chapter: 0);
        await _settleMicrotasks();
        expect(controller.snapshot.value.playing, isTrue);

        wall = wall.add(const Duration(seconds: 2));
        elapsed += const Duration(seconds: 2);
        output.emitPosition(const Duration(seconds: 2));
        await _settleMicrotasks();

        wall = wall.add(const Duration(seconds: 2));
        elapsed += const Duration(seconds: 2);
        output.emitPosition(const Duration(seconds: 4));
        await _settleMicrotasks();

        // Failure triggers snapshot change (playing == false), flushing 4s.
        output.emitPositionError(const SpeechFailure('播放中断'));
        await _settleMicrotasks();
        await session.settled;

        expect(controller.snapshot.value.phase, ListeningPhase.failed);
        expect(controller.snapshot.value.playing, isFalse);
        expect(controller.snapshot.value.requestingPlayback, isFalse);
        expect(moments.verifiedTotalSeconds, 4);

        // Even if a stray position arrives after failure, timer stays stopped.
        wall = wall.add(const Duration(seconds: 5));
        elapsed += const Duration(seconds: 5);
        output.emitPosition(const Duration(seconds: 9));
        await _settleMicrotasks();
        await session.settled;
        expect(moments.verifiedTotalSeconds, 4);
      },
    );
  });
}
