import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_backup.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/pages.dart';
import 'package:wenku8_flutter/reader_book_style.dart';
import 'package:wenku8_flutter/reader_catalogue.dart';
import 'package:wenku8_flutter/reader_paged_view.dart';
import 'package:wenku8_flutter/reader_preferences.dart';
import 'package:wenku8_flutter/reader_tools.dart';

const _longChapter = '''
第一段正文，用来验证阅读器最大行宽和分页宽度。调整行宽之后，每一页的可用文字宽度应当随之变化，并保持源段落锚点不变。这里继续补足字数，让段落足够长，能够被多次换行。第一段正文，继续补足字数，让段落足够长。第一段正文，继续补足字数，让段落足够长。第一段正文，继续补足字数，让段落足够长。
第二段正文，用来验证分页时页数与宽度之间的关系。行长受限后，页面会更早换行。
第三段正文，用来验证阅读器在竖屏和小平板上的单栏布局。调整行宽之后，分页宽度应当变化。
''';

const _sampleBook = Novel(
  id: 4101,
  title: '行宽样本',
  author: '测试作者',
  genre: '',
  summary: '',
  colors: [Colors.brown, Colors.grey],
  chapters: [
    NovelChapter('第一章', _longChapter, id: 11),
    NovelChapter('第二章', '第二章正文。', id: 22),
    NovelChapter('第三章', '第三章正文。', id: 33),
  ],
);

Future<LibraryState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return LibraryState(prefs);
}

void _useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<LibraryState> _openReader(
  WidgetTester tester, {
  required Size size,
  ReaderMode mode = ReaderMode.paged,
  double? maxContentWidth,
  bool chromeVisible = true,
}) async {
  _useSize(tester, size);
  final state = await _state();
  addTearDown(state.dispose);
  if (chromeVisible) await state.setReaderChromeVisible(true);
  await state.setReaderPreferences(
    state
        .readerPreferencesFor(_sampleBook.id)
        .copyWith(mode: mode, maxContentWidth: maxContentWidth),
    persist: false,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: ReaderPage(
        novel: _sampleBook,
        state: state,
        repository: const DemoNovelRepository(),
        initialChapter: 0,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _closeReader(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

ReaderPagedController _paged(WidgetTester tester) =>
    tester.widget<ReaderPagedView>(find.byType(ReaderPagedView)).controller;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReaderWindowLayout logical window decisions', () {
    test('portrait windows keep one comfortable column without a sidebar', () {
      final compact = ReaderWindowLayout.resolve(
        windowWidth: 360,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(compact.sidebarVisible, isFalse);
      expect(compact.spread, isFalse);
      expect(compact.columnWidth, 360);
      expect(compact.lineWidth, 308);

      final smallTablet = ReaderWindowLayout.resolve(
        windowWidth: 600,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(smallTablet.sidebarVisible, isFalse);
      expect(smallTablet.spread, isFalse);
      expect(smallTablet.columnWidth, 600);
      expect(smallTablet.lineWidth, 548);

      final tablet = ReaderWindowLayout.resolve(
        windowWidth: 720,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(tablet.sidebarVisible, isFalse);
      expect(tablet.spread, isFalse);
      expect(tablet.lineWidth, defaultReaderContentWidth);
      expect(tablet.columnWidth, defaultReaderContentWidth + 52);
      expect(tablet.extraLeft, 14);
    });

    test('wide windows show the sidebar only when content remains wide', () {
      final foldInner = ReaderWindowLayout.resolve(
        windowWidth: 840,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(foldInner.sidebarVisible, isFalse);

      final landscapeTablet = ReaderWindowLayout.resolve(
        windowWidth: 1080,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(landscapeTablet.sidebarVisible, isTrue);
      expect(landscapeTablet.sidebarWidth, readerCatalogueSidebarWidth);
      expect(landscapeTablet.contentRegionWidth, 760);
      expect(landscapeTablet.spread, isFalse);
      expect(landscapeTablet.lineWidth, defaultReaderContentWidth);
      expect(landscapeTablet.columnWidth, defaultReaderContentWidth + 52);
      expect(landscapeTablet.extraLeft, 34);

      final largeTablet = ReaderWindowLayout.resolve(
        windowWidth: 1280,
        maxContentWidth: defaultReaderContentWidth,
        paginated: true,
      );
      expect(largeTablet.sidebarVisible, isTrue);
      expect(largeTablet.spread, isTrue);
      expect(largeTablet.lineWidth, 428);
      expect(largeTablet.columnWidth, 960);
      expect(
        largeTablet.lineWidth,
        lessThanOrEqualTo(defaultReaderContentWidth),
      );
    });

    test('sidebar capability follows remaining width, not orientation', () {
      for (final (width, capable) in [
        (959.0, false),
        (960.0, true),
        (1080.0, true),
        (1280.0, true),
      ]) {
        final window = ReaderWindowLayout.resolve(
          windowWidth: width,
          maxContentWidth: defaultReaderContentWidth,
          paginated: false,
        );
        expect(window.sidebarCapable, capable, reason: 'width $width');
        expect(window.sidebarVisible, capable, reason: 'width $width');
      }
      final collapsed = ReaderWindowLayout.resolve(
        windowWidth: 1080,
        maxContentWidth: defaultReaderContentWidth,
        paginated: false,
        sidebarOpen: false,
      );
      expect(collapsed.sidebarCapable, isTrue);
      expect(collapsed.sidebarVisible, isFalse);
    });

    test('adjusting max content width narrows the line and spread leaves', () {
      final narrow = ReaderWindowLayout.resolve(
        windowWidth: 600,
        maxContentWidth: 420,
        paginated: true,
      );
      expect(narrow.lineWidth, 420);
      expect(narrow.columnWidth, 472);
      expect(narrow.extraLeft, 64);

      final cappedSpread = ReaderWindowLayout.resolve(
        windowWidth: 1280,
        maxContentWidth: 360,
        paginated: true,
      );
      expect(cappedSpread.sidebarVisible, isTrue);
      expect(cappedSpread.spread, isTrue);
      expect(cappedSpread.lineWidth, 360);
      expect(cappedSpread.extraLeft, 68);
    });
  });

  group('maxContentWidth preference compatibility', () {
    test('legacy reader preferences without the field keep defaults', () {
      final legacy = ReaderPreferences(mode: ReaderMode.paged).toJson()
        ..remove('maxContentWidth');
      expect(legacy.containsKey('maxContentWidth'), isFalse);
      final restored = ReaderPreferences.fromJson(legacy);
      expect(restored.maxContentWidth, defaultReaderContentWidth);
      expect(
        restored.layoutKey,
        const ReaderPreferences(mode: ReaderMode.paged).layoutKey,
      );

      final minimal = ReaderPreferences.fromJson({'mode': 'paged'});
      expect(minimal.maxContentWidth, defaultReaderContentWidth);
    });

    test('custom width persists, changes layout key and round-trips', () {
      final custom = const ReaderPreferences(
        mode: ReaderMode.paged,
      ).copyWith(maxContentWidth: 420);
      final json = custom.toJson();
      expect(json['maxContentWidth'], 420);
      expect(
        custom.layoutKey,
        isNot(const ReaderPreferences(mode: ReaderMode.paged).layoutKey),
      );
      final restored = ReaderPreferences.fromJson(json);
      expect(restored.maxContentWidth, 420);
      expect(restored.layoutKey, custom.layoutKey);
      expect(
        ReaderPreferences.fromJson(
          custom.copyWith(maxContentWidth: defaultReaderContentWidth).toJson(),
        ).maxContentWidth,
        defaultReaderContentWidth,
      );
    });

    test('out-of-range width is rejected by preferences and backups', () async {
      for (final value in [0, 100, 2000, 'wide', double.nan]) {
        expect(
          () => ReaderPreferences.fromJson({'maxContentWidth': value}),
          throwsFormatException,
          reason: '$value',
        );
      }
      await LibraryBackup.fromRecords({
        'readerPreferences': jsonEncode({'mode': 'paged'}),
      });
      await expectLater(
        LibraryBackup.fromRecords({
          'readerPreferences': jsonEncode({'maxContentWidth': 5000}),
        }),
        throwsFormatException,
      );
    });

    test('per-book style layout accepts and preserves the width key', () {
      final style = ReaderBookStyle(
        preferences: const ReaderPreferences().copyWith(maxContentWidth: 480),
        fontSize: 19,
        lineHeight: 1.72,
        typeface: 'system',
      );
      final json = style.toJson();
      expect((json['layout'] as Map)['maxContentWidth'], 480);
      final restored = ReaderBookStyle.fromJson(json);
      expect(restored.preferences.maxContentWidth, 480);

      final legacy = ReaderBookStyle(
        preferences: const ReaderPreferences(),
        fontSize: 19,
        lineHeight: 1.72,
        typeface: 'system',
      ).toJson();
      expect((legacy['layout'] as Map).containsKey('maxContentWidth'), isFalse);
      expect(
        ReaderBookStyle.fromJson(legacy).preferences.maxContentWidth,
        defaultReaderContentWidth,
      );
    });
  });

  testWidgets('360x800 keeps one page and opens the catalogue as a sheet', (
    tester,
  ) async {
    await _openReader(tester, size: const Size(360, 800));
    expect(
      find.byKey(const ValueKey('reader-catalogue-sidebar')),
      findsNothing,
    );
    expect(find.byType(ReaderCatalogue), findsNothing);
    final controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugBookLayout!.count, 1);
    expect(controller.debugPagination!.size.width, closeTo(308, .5));

    await tester.tap(find.byKey(const ValueKey('reader-catalogue-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderCatalogue), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reader-catalogue-sidebar')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('reader-catalogue-close')));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderCatalogue), findsNothing);
    expect(tester.takeException(), isNull);
    await _closeReader(tester);
  });

  testWidgets('600x960 and 720x1080 portrait windows stay single column', (
    tester,
  ) async {
    for (final (size, expectedWidth) in [
      (const Size(600, 960), 548.0),
      (const Size(720, 1080), 640.0),
    ]) {
      await _openReader(tester, size: size);
      expect(
        find.byKey(const ValueKey('reader-catalogue-sidebar')),
        findsNothing,
        reason: '$size',
      );
      final controller = _paged(tester);
      expect(controller.ready, isTrue, reason: '$size');
      expect(controller.debugBookLayout!.count, 1, reason: '$size');
      expect(
        controller.debugPagination!.size.width,
        closeTo(expectedWidth, .5),
        reason: '$size',
      );
      expect(tester.takeException(), isNull, reason: '$size');
      await _closeReader(tester);
    }
  });

  testWidgets('1080x720 and 1280x800 show the collapsible sidebar', (
    tester,
  ) async {
    for (final (size, pages, lineWidth) in [
      (const Size(1080, 720), 1, 640.0),
      (const Size(1280, 800), 2, 428.0),
    ]) {
      await _openReader(tester, size: size);
      expect(
        find.byKey(const ValueKey('reader-catalogue-sidebar')),
        findsOneWidget,
        reason: '$size',
      );
      expect(find.byType(ReaderCatalogue), findsOneWidget, reason: '$size');
      final controller = _paged(tester);
      expect(controller.ready, isTrue, reason: '$size');
      expect(controller.debugBookLayout!.count, pages, reason: '$size');
      expect(
        controller.debugBookLayout!.pageSize.width,
        closeTo(lineWidth, .5),
        reason: '$size',
      );
      expect(tester.takeException(), isNull, reason: '$size');
      await _closeReader(tester);
    }
  });

  testWidgets('scroll mode caps the paragraph width on portrait tablets', (
    tester,
  ) async {
    for (final (size, expectedWidth) in [
      (const Size(600, 960), 548.0),
      (const Size(720, 1080), 640.0),
    ]) {
      await _openReader(tester, size: size, mode: ReaderMode.scroll);
      expect(
        find.byKey(const ValueKey('reader-catalogue-sidebar')),
        findsNothing,
        reason: '$size',
      );
      final paragraph = find.byKey(const ValueKey('paragraph-anchor-0-0'));
      expect(paragraph, findsOneWidget, reason: '$size');
      expect(
        tester.getSize(paragraph).width,
        closeTo(expectedWidth, 1),
        reason: '$size',
      );
      expect(tester.takeException(), isNull, reason: '$size');
      await _closeReader(tester);
    }
  });

  testWidgets('adjusting the line width slider changes pagination width', (
    tester,
  ) async {
    final state = await _openReader(
      tester,
      size: const Size(600, 960),
      maxContentWidth: defaultReaderContentWidth,
    );
    var controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugPagination!.size.width, closeTo(548, .5));

    await tester.tap(find.byKey(const ValueKey('reader-settings-entry')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('reader-settings-category-page')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reader-margin-slider')), findsOneWidget);
    final control = find.byKey(const ValueKey('reader-line-width-control'));
    expect(control, findsOneWidget);
    final slider = tester.widget<ReaderValueSlider>(control);
    expect(slider.min, minimumReaderContentWidth);
    expect(slider.max, maximumReaderContentWidth);
    expect(slider.value, defaultReaderContentWidth);
    slider.onCommitted!(420);
    await tester.pumpAndSettle();
    expect(state.readerPreferences.maxContentWidth, 420);

    // Close the tools sheet and let the reader relayout with the new width.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugPagination!.size.width, closeTo(420, .5));
    expect(tester.takeException(), isNull);
    await _closeReader(tester);
  });
}
