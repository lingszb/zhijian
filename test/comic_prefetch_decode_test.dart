import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/comic_image_enhancements.dart';
import 'package:wenku8_flutter/reader_illustrations.dart';

/// Header bytes that no image codec can inspect as positive dimensions.
/// A fresh list per use keeps per-buffer size caches isolated across tests.
Uint8List _broken() => Uint8List.fromList([0xde, 0xad, 0xbe, 0xef, 0x01, 0x02]);

Future<Uint8List> _pixels(
  WidgetTester tester, {
  int width = 20,
  int height = 30,
}) async => (await tester.runAsync(() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = Colors.pink,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.png,
  ))!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return bytes;
}))!;

Future<void> _turn() => Future<void>.delayed(Duration.zero);

Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await _turn();
  }
  expect(condition(), isTrue);
}

Future<void> _drain([int turns = 8]) async {
  for (var i = 0; i < turns; i++) {
    await _turn();
  }
}

void main() {
  testWidgets('comic prefetch bounds unknown dimensions with fallback width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cache = ReaderIllustrationCache(
      offlineReader: (_) async => _broken(),
    );
    addTearDown(cache.clearMemory);
    final providers = <ImageProvider>[];
    cache.precacheOverride = (provider, onError) async {
      providers.add(provider);
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    final sizesSeen = <Size>[];
    await tester.runAsync(
      () => cache.prefetch(
        ['cached-image:unknown'],
        context: context,
        available: const Size(400, 800),
        current: () => true,
        comicWidth: (size) {
          sizesSeen.add(size);
          return comicDecodeWidth(size, 800, detail: false);
        },
      ),
    );
    expect(sizesSeen, isEmpty);
    expect(providers, hasLength(1));
    final provider = providers.single;
    expect(provider, isA<ResizeImage>());
    final resized = provider as ResizeImage;
    // available (400) * devicePixelRatio (2), detail false.
    expect(resized.width, 800);
    expect(resized.policy, ResizeImagePolicy.fit);
    expect(resized.imageProvider, isA<MemoryImage>());
  });

  testWidgets('comic prefetch caps fallback width for very wide viewports', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(8000, 16000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cache = ReaderIllustrationCache(
      offlineReader: (_) async => _broken(),
    );
    addTearDown(cache.clearMemory);
    final providers = <ImageProvider>[];
    cache.precacheOverride = (provider, onError) async {
      providers.add(provider);
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.runAsync(
      () => cache.prefetch(
        ['cached-image:wide'],
        context: context,
        available: const Size(4000, 8000),
        current: () => true,
        comicWidth: (size) => comicDecodeWidth(size, 8000, detail: false),
      ),
    );
    final resized = providers.single as ResizeImage;
    expect(resized.width, comicFallbackDecodeWidth(8000, detail: false));
    expect(resized.width, 2896);
    expect(resized.policy, ResizeImagePolicy.fit);
  });

  testWidgets('comic prefetch never leaves a null comic width unbounded', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cache = ReaderIllustrationCache(
      offlineReader: (_) async => _broken(),
    );
    addTearDown(cache.clearMemory);
    final providers = <ImageProvider>[];
    cache.precacheOverride = (provider, onError) async {
      providers.add(provider);
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.runAsync(
      () => cache.prefetch(
        ['cached-image:null-width'],
        context: context,
        available: const Size(390, 844),
        current: () => true,
        comicWidth: (_) => null,
      ),
    );
    expect(providers, hasLength(1));
    final resized = providers.single;
    expect(resized, isA<ResizeImage>());
    final provider = resized as ResizeImage;
    expect(provider.width, 390);
    expect(provider.policy, ResizeImagePolicy.fit);
  });

  testWidgets('comic prefetch keeps known-size comicDecodeWidth behavior', (
    tester,
  ) async {
    final bytes = await _pixels(tester, width: 400, height: 200);
    final cache = ReaderIllustrationCache(offlineReader: (_) async => bytes);
    addTearDown(cache.clearMemory);
    final providers = <ImageProvider>[];
    cache.precacheOverride = (provider, onError) async {
      providers.add(provider);
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    final sizesSeen = <Size>[];
    await tester.runAsync(
      () => cache.prefetch(
        ['cached-image:known-large'],
        context: context,
        available: const Size(400, 800),
        current: () => true,
        comicWidth: (size) {
          sizesSeen.add(size);
          return comicDecodeWidth(size, 200, detail: false);
        },
      ),
    );
    expect(sizesSeen, [const Size(400, 200)]);
    final resized = providers.single as ResizeImage;
    expect(resized.width, 200);
    expect(resized.policy, ResizeImagePolicy.exact);
    expect(cache.sizeOf('cached-image:known-large'), const Size(400, 200));

    // A known image narrower than the target keeps the native-size key.
    providers.clear();
    final smallSizes = <Size>[];
    await tester.runAsync(
      () => cache.prefetch(
        ['cached-image:known-small'],
        context: context,
        available: const Size(400, 800),
        current: () => true,
        comicWidth: (size) {
          smallSizes.add(size);
          return comicDecodeWidth(size, 800, detail: false);
        },
      ),
    );
    expect(smallSizes, [const Size(400, 200)]);
    expect(providers.single, isNot(isA<ResizeImage>()));
    expect(providers.single, isA<MemoryImage>());
  });

  testWidgets('stale generation never starts a speculative decode', (
    tester,
  ) async {
    const url = 'cached-image:stale';
    final loads = <String, Completer<Uint8List>>{};
    final cache = ReaderIllustrationCache(
      offlineReader: (url) => (loads[url] ??= Completer<Uint8List>()).future,
    );
    addTearDown(cache.clearMemory);
    var decodeCalls = 0;
    cache.precacheOverride = (provider, onError) async {
      decodeCalls++;
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    var generation = 1;
    await tester.runAsync(() async {
      final running = cache.prefetch(
        [url],
        context: context,
        available: const Size(400, 800),
        current: () => generation == 1,
        comicWidth: (size) => comicDecodeWidth(size, 200, detail: false),
      );
      await _until(() => loads.containsKey(url));
      generation = 2;
      loads[url]!.complete(_broken());
      await running;
    });
    expect(decodeCalls, 0);
    expect(cache.prefetchDecodeStarts, 0);
    expect(cache.prefetchDecodeActive, 0);
  });

  testWidgets('stale generation stops before its next queued decode', (
    tester,
  ) async {
    final bytes = await _pixels(tester, width: 400, height: 200);
    final cache = ReaderIllustrationCache(offlineReader: (_) async => bytes);
    addTearDown(cache.clearMemory);
    final gates = <Completer<void>>[];
    cache.precacheOverride = (provider, onError) {
      final gate = Completer<void>();
      gates.add(gate);
      return gate.future;
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    var generation = 1;
    await tester.runAsync(() async {
      final running = cache.prefetch(
        ['cached-image:first', 'cached-image:second'],
        context: context,
        available: const Size(400, 800),
        current: () => generation == 1,
        comicWidth: (size) => comicDecodeWidth(size, 200, detail: false),
      );
      await _until(() => gates.isNotEmpty);
      generation = 2;
      gates.first.complete();
      await running;
      await _drain();
    });
    expect(gates, hasLength(1));
    expect(cache.prefetchDecodeStarts, 1);
    expect(cache.prefetchDecodePeak, 1);
    expect(cache.prefetchDecodeActive, 0);
    expect(cache.prefetchRecordedResults, 0);
  });

  testWidgets(
    'prefetch decode limit serializes overlapping generations and drops stale results',
    (tester) async {
      final bytes = await _pixels(tester, width: 400, height: 200);
      final cache = ReaderIllustrationCache(
        offlineReader: (_) async => bytes,
        maxPrefetchDecodes: 1,
      );
      addTearDown(cache.clearMemory);
      final gates = <Completer<void>>[];
      cache.precacheOverride = (provider, onError) {
        final gate = Completer<void>();
        gates.add(gate);
        return gate.future;
      };
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (value) {
              context = value;
              return const SizedBox();
            },
          ),
        ),
      );
      var generation = 1;
      await tester.runAsync(() async {
        final first = cache.prefetch(
          ['cached-image:one'],
          context: context,
          available: const Size(400, 800),
          current: () => generation == 1,
          comicWidth: (size) => comicDecodeWidth(size, 200, detail: false),
        );
        await _until(() => gates.length == 1);
        expect(cache.prefetchDecodeStarts, 1);
        expect(cache.prefetchDecodeActive, 1);
        expect(cache.prefetchDecodePeak, 1);

        generation = 2;
        final second = cache.prefetch(
          ['cached-image:two'],
          context: context,
          available: const Size(400, 800),
          current: () => generation == 2,
          comicWidth: (size) => comicDecodeWidth(size, 200, detail: false),
        );
        await _drain();
        // The second generation waits for the uncancellable in-flight decode.
        expect(gates, hasLength(1));
        expect(cache.prefetchDecodeStarts, 1);
        expect(cache.prefetchDecodeActive, 1);
        expect(cache.prefetchDecodePeak, 1);

        gates[0].complete();
        await first;
        await _until(() => gates.length == 2);
        expect(cache.prefetchDecodeStarts, 2);
        expect(cache.prefetchDecodePeak, 1);
        expect(cache.prefetchDecodeActive, 1);
        // The finished stale decode was not recorded as the current page.
        expect(cache.prefetchRecordedResults, 0);

        gates[1].complete();
        await second;
      });
      expect(cache.prefetchDecodeStarts, 2);
      expect(cache.prefetchDecodePeak, 1);
      expect(cache.prefetchDecodeActive, 0);
      expect(cache.prefetchRecordedResults, 1);
    },
  );

  testWidgets(
    'prefetch decode timeout keeps the slot until the hung decode ends',
    (tester) async {
      final bytes = await _pixels(tester, width: 400, height: 200);
      final cache = ReaderIllustrationCache(
        offlineReader: (_) async => bytes,
        prefetchDecodeTimeout: const Duration(milliseconds: 40),
      );
      addTearDown(cache.clearMemory);
      late final Completer<void> gate;
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (value) {
              context = value;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        gate = Completer<void>();
        cache.precacheOverride = (provider, onError) => gate.future;
        final running = cache.prefetch(
          ['cached-image:timeout'],
          context: context,
          available: const Size(400, 800),
          current: () => true,
          comicWidth: (size) => comicDecodeWidth(size, 200, detail: false),
        );
        await _until(() => cache.prefetchDecodeActive == 1);
        await running;
        expect(cache.prefetchDecodeActive, 1);
        expect(cache.prefetchRecordedResults, 0);
        gate.complete();
        await _until(() => cache.prefetchDecodeActive == 0);
      });
      expect(cache.prefetchDecodePeak, 1);
      expect(cache.prefetchDecodeActive, 0);
    },
  );
}
