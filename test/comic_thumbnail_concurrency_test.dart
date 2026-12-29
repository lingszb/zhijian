import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/comic_reader_view.dart';
import 'package:wenku8_flutter/comic_thumbnail_strip.dart';
import 'package:wenku8_flutter/reader_illustrations.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

Future<void> _turn() => Future<void>.delayed(Duration.zero);

Future<void> _turns([int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await _turn();
  }
}

/// Flushes queued microtasks and frames inside a widget test without waiting
/// on real timers (the fake async clock only advances via pump).
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Tracks the body of scheduled thumbnail loads independently of the queue,
/// so a broken cap shows up in both this probe and the queue counters.
class _LoadProbe {
  final pending = <Completer<void>>[];
  int started = 0;
  int active = 0;
  int peak = 0;

  Future<void> Function() task() => () async {
    started++;
    active++;
    if (active > peak) peak = active;
    final gate = Completer<void>();
    pending.add(gate);
    try {
      await gate.future;
    } finally {
      active--;
    }
  };

  void release(int index) => pending[index].complete();

  Future<void> releaseAll(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await _settle(tester);
      final open = pending.where((gate) => !gate.isCompleted).toList();
      if (open.isEmpty) break;
      for (final gate in open) {
        gate.complete();
      }
    }
    await _settle(tester);
  }
}

ComicPageSequence _sequence(int count) => ComicPageSequence([
  for (var i = 0; i < count; i++)
    ComicReaderPage(
      url: 'wenku-local://1610612736/thumb-concurrency-$i.png',
      chapterIndex: 0,
      chapterId: 0x60000901,
      paragraph: i,
    ),
]);

Future<ComicReaderState> _pumpReader(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: ComicReaderView(
        title: '缩略图并发测试',
        pages: _sequence(6),
        initialIndex: 0,
        preferences: const ComicReaderPreferences(),
        onPreferencesChanged: (_) {},
        onPageChanged: (_) {},
        onExit: () {},
        loader: (_) async => Uint8List.fromList(_png),
        cache: ReaderIllustrationCache(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return tester.state<ComicReaderState>(find.byType(ComicReaderView));
}

void main() {
  group('comic thumbnail concurrency', () {
    testWidgets('strip queue is serial (peak 1)', (tester) async {
      final state = await _pumpReader(tester);
      final queue = state.stripThumbnailQueue;
      expect(queue.maxConcurrent, 1);
      final probe = _LoadProbe();
      for (var i = 0; i < 3; i++) {
        queue.schedule(probe.task());
      }
      await _settle(tester);
      expect(probe.started, 1);
      expect(probe.active, 1);
      expect(probe.peak, 1);
      expect(queue.started, 1);
      expect(queue.inFlight, 1);
      expect(queue.peakInFlight, 1);

      probe.release(0);
      await _settle(tester);
      expect(probe.started, 2);
      expect(probe.active, 1);
      expect(queue.inFlight, 1);
      expect(queue.peakInFlight, 1);

      await probe.releaseAll(tester);
      expect(probe.started, 3);
      expect(probe.active, 0);
      expect(probe.peak, 1);
      expect(queue.started, 3);
      expect(queue.inFlight, 0);
      expect(queue.peakInFlight, 1);
    });

    testWidgets('overview grid queue allows at most two lanes (peak 2)', (
      tester,
    ) async {
      final state = await _pumpReader(tester);
      state.debugOverviewOpen = true;
      final queue = state.gridThumbnailQueue;
      expect(queue.maxConcurrent, 2);
      final probe = _LoadProbe();
      for (var i = 0; i < 5; i++) {
        queue.schedule(probe.task());
      }
      await _settle(tester);
      expect(probe.started, 2);
      expect(probe.active, 2);
      expect(probe.peak, 2);
      expect(queue.started, 2);
      expect(queue.inFlight, 2);
      expect(queue.peakInFlight, 2);

      // Completing one lane frees exactly one slot.
      probe.release(1);
      await _settle(tester);
      expect(probe.started, 3);
      expect(probe.active, 2);
      expect(probe.peak, 2);
      expect(queue.inFlight, 2);
      expect(queue.peakInFlight, 2);

      probe.release(0);
      await _settle(tester);
      expect(probe.started, 4);
      expect(probe.active, 2);
      expect(probe.peak, 2);

      await probe.releaseAll(tester);
      expect(probe.started, 5);
      expect(probe.active, 0);
      expect(probe.peak, 2);
      expect(queue.started, 5);
      expect(queue.inFlight, 0);
      expect(queue.peakInFlight, 2);
      state.debugOverviewOpen = false;
    });

    testWidgets('grid tasks do not run after the overview closed', (
      tester,
    ) async {
      final state = await _pumpReader(tester);
      state.debugOverviewOpen = false;
      final queue = state.gridThumbnailQueue;
      final probe = _LoadProbe();
      queue.schedule(probe.task());
      await _settle(tester);
      expect(probe.started, 0);
      expect(queue.started, 0);
      expect(queue.inFlight, 0);

      state.debugOverviewOpen = true;
      queue.schedule(probe.task());
      await _settle(tester);
      expect(probe.started, 1);
      expect(queue.inFlight, 1);
      await probe.releaseAll(tester);
      expect(queue.inFlight, 0);
      state.debugOverviewOpen = false;
    });

    testWidgets('strip and grid thumbnails wait for the visible page decode', (
      tester,
    ) async {
      final state = await _pumpReader(tester);
      state.debugOverviewOpen = true;
      final strip = state.stripThumbnailQueue;
      final grid = state.gridThumbnailQueue;
      final visible = Completer<void>();
      state.debugVisibleDecode = visible.future;
      final stripProbe = _LoadProbe();
      final gridProbe = _LoadProbe();
      strip.schedule(stripProbe.task());
      strip.schedule(stripProbe.task());
      for (var i = 0; i < 3; i++) {
        grid.schedule(gridProbe.task());
      }
      await _settle(tester);
      expect(stripProbe.started, 0);
      expect(gridProbe.started, 0);
      expect(strip.inFlight, 0);
      expect(grid.inFlight, 0);
      expect(strip.started, 0);
      expect(grid.started, 0);

      visible.complete();
      await _settle(tester);
      // Visible decode finished: strip still serial, grid starts two lanes.
      expect(stripProbe.started, 1);
      expect(stripProbe.peak, 1);
      expect(strip.inFlight, 1);
      expect(strip.peakInFlight, 1);
      expect(gridProbe.started, 2);
      expect(gridProbe.peak, 2);
      expect(grid.inFlight, 2);
      expect(grid.peakInFlight, 2);

      await stripProbe.releaseAll(tester);
      await gridProbe.releaseAll(tester);
      expect(stripProbe.started, 2);
      expect(stripProbe.peak, 1);
      expect(strip.peakInFlight, 1);
      expect(gridProbe.started, 3);
      expect(gridProbe.peak, 2);
      expect(grid.peakInFlight, 2);
      expect(strip.inFlight, 0);
      expect(grid.inFlight, 0);
      state.debugVisibleDecode = null;
      state.debugOverviewOpen = false;
    });

    test(
      'queue re-checks a newer visible decode after the first completes',
      () async {
        final first = Completer<void>();
        final second = Completer<void>();
        Future<void>? pending = first.future;
        final queue = ComicThumbnailQueue(
          maxConcurrent: 1,
          visibleDecode: () => pending,
        );
        var started = 0;
        queue.schedule(() async {
          started++;
        });
        await _turns();
        expect(started, 0);
        expect(queue.inFlight, 0);

        pending = second.future;
        first.complete();
        await _turns();
        expect(started, 0);
        expect(queue.started, 0);

        second.complete();
        await _turns();
        expect(started, 1);
        expect(queue.started, 1);
        expect(queue.inFlight, 0);
        expect(queue.peakInFlight, 1);
      },
    );

    test(
      'stuck visible decode times out without starting the thumbnail',
      () async {
        final pending = Completer<void>();
        final queue = ComicThumbnailQueue(
          maxConcurrent: 1,
          visibleDecode: () => pending.future,
          visibleDecodeTimeout: const Duration(milliseconds: 40),
        );
        var started = 0;
        queue.schedule(() async {
          started++;
        });
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(started, 0);
        expect(queue.started, 0);
        expect(queue.inFlight, 0);
        pending.complete();
      },
    );
  });
}
