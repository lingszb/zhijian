import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/archive_wave.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_workspace.dart';
import 'package:wenku8_flutter/reader_book_layout.dart';

const _margin = 26.0;

const _sampleBook = Novel(
  id: 3101,
  title: '样本书',
  author: '示例作者',
  genre: '',
  summary: '用于逻辑尺寸布局测试的样本。',
  colors: [Colors.blue, Colors.grey],
  chapters: [NovelChapter('第一章', '正文', id: 1)],
);

Widget _shelf() => MaterialApp(
  home: Scaffold(
    body: ArchiveFileCarousel(
      books: const [_sampleBook],
      repeatFill: false,
      reduceMotion: true,
      onOpen: (_, _) {},
    ),
  ),
);

Widget _workspace(List<bool> opened) => MaterialApp(
  home: LibraryWorkspace(
    reduceMotion: true,
    child: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            key: const ValueKey('m3-open-detail'),
            onPressed: () => opened.add(
              LibraryWorkspace.open(
                context,
                'm3-book',
                (_) => const SizedBox.expand(key: ValueKey('m3-detail')),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('ReaderBookLayout logical window samples', () {
    const samples = <(Size, int)>[
      (Size(600, 960), 1),
      (Size(720, 1080), 2),
      (Size(840, 900), 2),
      (Size(360, 800), 1),
      (Size(1080, 720), 2),
    ];

    test('tablet and fold sample sizes choose the expected leaves', () {
      for (final (viewport, count) in samples) {
        final layout = ReaderBookLayout.resolve(
          viewport: viewport,
          margin: _margin,
        );
        expect(layout.count, count, reason: '$viewport');
        for (final page in layout.pages) {
          expect(page.left, greaterThanOrEqualTo(0), reason: '$viewport');
          expect(page.top, greaterThanOrEqualTo(0), reason: '$viewport');
          expect(
            page.right,
            lessThanOrEqualTo(viewport.width),
            reason: '$viewport',
          );
          expect(
            page.bottom,
            lessThanOrEqualTo(viewport.height),
            reason: '$viewport',
          );
          expect(page.width, greaterThan(0), reason: '$viewport');
          expect(page.height, greaterThan(0), reason: '$viewport');
        }
        if (count == 2) {
          expect(layout.pages[0].right, lessThan(layout.pages[1].left));
          expect(layout.pages[0].size, layout.pages[1].size);
          expect(layout.spine, isNotNull, reason: '$viewport');
        } else {
          expect(layout.pages.single, Offset.zero & viewport);
          expect(layout.spine, isNull, reason: '$viewport');
        }
      }
    });

    test('split widths 320/599/600/601/839/840 stay inside the window', () {
      const widths = [320.0, 599.0, 600.0, 601.0, 839.0, 840.0];
      const counts = [1, 1, 1, 1, 2, 2];
      for (var i = 0; i < widths.length; i++) {
        final viewport = Size(widths[i], 900);
        final layout = ReaderBookLayout.resolve(
          viewport: viewport,
          margin: _margin,
        );
        expect(layout.count, counts[i], reason: 'width ${widths[i]}');
        expect(layout.pages.first.left, greaterThanOrEqualTo(0));
        expect(layout.pages.last.right, lessThanOrEqualTo(viewport.width));
        for (final page in layout.pages) {
          expect(page.top, 0);
          expect(page.bottom, 900);
        }
        if (counts[i] == 1) {
          expect(layout.pages.single, Offset.zero & viewport);
          expect(layout.spine, isNull);
        } else {
          final gap = layout.pages[1].left - layout.pages[0].right;
          expect(gap, greaterThanOrEqualTo(40));
          expect(layout.pages[0].width, layout.pages[1].width);
          expect(layout.spine, isNotNull);
        }
      }
    });

    test('plain resize changes pagination with width, not orientation', () {
      const small = Size(360, 800);
      const inner = Size(840, 900);
      final before = ReaderBookLayout.resolve(viewport: small, margin: _margin);
      final resized = ReaderBookLayout.resolve(
        viewport: inner,
        margin: _margin,
      );
      final back = ReaderBookLayout.resolve(viewport: small, margin: _margin);
      expect(before.count, 1);
      expect(resized.count, 2);
      expect(resized.spine, isNotNull);
      expect(back.key, before.key);
    });

    testWidgets('reader spread leaves render inside every sample window', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const viewports = [
        Size(600, 960),
        Size(720, 1080),
        Size(840, 900),
        Size(360, 800),
        Size(1080, 720),
        Size(320, 900),
        Size(599, 900),
        Size(600, 900),
        Size(601, 900),
        Size(839, 900),
        Size(840, 900),
      ];
      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        final layout = ReaderBookLayout.resolve(
          viewport: viewport,
          margin: _margin,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ReaderBookSpread(
                layout: layout,
                pages: [
                  for (var i = 0; i < layout.count; i++)
                    SizedBox.expand(key: ValueKey('m3-leaf-$i')),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$viewport');
        for (var i = 0; i < layout.count; i++) {
          final rect = tester.getRect(find.byKey(ValueKey('m3-leaf-$i')));
          expect(rect, layout.pages[i], reason: '$viewport leaf $i');
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(viewport.width));
          expect(rect.bottom, lessThanOrEqualTo(viewport.height));
        }
      }
    });
  });

  group('archive shelf layout uses parent width only', () {
    const compactSizes = [
      Size(320, 800),
      Size(360, 800),
      Size(599, 900),
      Size(600, 960),
      Size(601, 900),
      Size(720, 1080),
      Size(839, 900),
      Size(840, 900),
      Size(879, 1000),
      Size(840, 700),
    ];

    for (final size in compactSizes) {
      testWidgets(
        'compact shelf at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(_shelf());
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('archive-shelf-wide')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('archive-shelf-open')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    const wideSizes = [
      Size(880, 1000),
      Size(900, 1200),
      Size(1080, 720),
      Size(1280, 800),
    ];

    for (final size in wideSizes) {
      testWidgets(
        'wide shelf at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(_shelf());
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('archive-shelf-wide')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('archive-shelf-wide-title')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('archive-shelf-open')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('portrait width above breakpoint is not forced compact', (
      tester,
    ) async {
      const size = Size(900, 1200);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_shelf());
      await tester.pumpAndSettle();
      // 900x1200 is a portrait window; wide chrome must follow width alone.
      expect(
        MediaQuery.orientationOf(tester.element(find.byType(Scaffold))),
        Orientation.portrait,
      );
      expect(find.byKey(const ValueKey('archive-shelf-wide')), findsOneWidget);
      expect(find.byKey(const ValueKey('archive-shelf-open')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group(
    'LibraryWorkspace collapses the auxiliary pane below its breakpoint',
    () {
      const narrowSizes = [
        Size(320, 800),
        Size(360, 800),
        Size(599, 900),
        Size(600, 960),
        Size(601, 900),
        Size(720, 1080),
        Size(839, 900),
        Size(840, 900),
        Size(999, 500),
        Size(1000, 499),
      ];

      for (final size in narrowSizes) {
        testWidgets(
          'narrow workspace at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final opened = <bool>[];
            await tester.pumpWidget(_workspace(opened));
            await tester.tap(find.byKey(const ValueKey('m3-open-detail')));
            await tester.pump();
            expect(opened, [false]);
            expect(
              find.byKey(const ValueKey('library-detail-pane')),
              findsNothing,
            );
            expect(find.byKey(const ValueKey('m3-detail')), findsNothing);
            final master = tester.getSize(
              find.byKey(const ValueKey('library-master-pane')),
            );
            expect(master.width, lessThanOrEqualTo(1200));
            expect(master.width, lessThanOrEqualTo(size.width));
            expect(tester.takeException(), isNull);
          },
        );
      }

      const wideSizes = [Size(1000, 500), Size(1280, 800)];

      for (final size in wideSizes) {
        testWidgets(
          'wide workspace at ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final opened = <bool>[];
            await tester.pumpWidget(_workspace(opened));
            await tester.tap(find.byKey(const ValueKey('m3-open-detail')));
            await tester.pump();
            expect(opened, [true]);
            expect(find.byKey(const ValueKey('m3-detail')), findsOneWidget);
            final split = (size.width - 24) / 2;
            final detail = tester.getRect(
              find.byKey(const ValueKey('library-detail-pane')),
            );
            expect(detail.left, closeTo(split + 24, .01));
            expect(detail.right, closeTo(size.width, .01));
            expect(detail.width, closeTo(split, .01));
            final master = tester.getRect(
              find.byKey(const ValueKey('library-master-pane')),
            );
            expect(master.width, closeTo(split, .01));
            expect(tester.takeException(), isNull);
          },
        );
      }
    },
  );
}
