import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/pages.dart';
import 'package:wenku8_flutter/reader_catalogue.dart';
import 'package:wenku8_flutter/reader_paged_view.dart';
import 'package:wenku8_flutter/reader_preferences.dart';

final _book = Novel(
  id: 4201,
  title: '侧栏样本',
  author: '测试作者',
  genre: '',
  summary: '',
  colors: const [Colors.blueGrey, Colors.grey],
  chapters: [
    NovelChapter(
      '第一章',
      List.generate(
        120,
        (i) => '第$i段正文，用于验证目录侧栏展开与收起后的源锚点恢复。每一段都需要足够长，以便分页和换行产生稳定的阅读位置。',
      ).join('\n\n'),
      id: 11,
    ),
    NovelChapter('第二章', '第二章正文，用于验证目录联动。', id: 22),
    NovelChapter('第三章', '第三章正文，用于验证目录联动。', id: 33),
  ],
);

Future<LibraryState> _state(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = LibraryState(prefs);
  addTearDown(state.dispose);
  return state;
}

Future<LibraryState> _open(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final state = await _state(tester);
  await state.setReaderChromeVisible(true);
  await state.setReaderPreferences(
    state.readerPreferencesFor(_book.id).copyWith(mode: ReaderMode.paged),
    persist: false,
  );
  await state.savePosition(
    novel: _book,
    chapter: 0,
    offset: .4,
    maximum: 1,
    width: 600,
    paragraphIndex: 60,
    textOffset: 0,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: ReaderPage(
        novel: _book,
        state: state,
        repository: const DemoNovelRepository(),
        initialChapter: 0,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

ReaderPagedController _paged(WidgetTester tester) =>
    tester.widget<ReaderPagedView>(find.byType(ReaderPagedView)).controller;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('collapsing and expanding the sidebar keeps the source anchor', (
    tester,
  ) async {
    final state = await _open(tester, const Size(1080, 720));
    final sidebar = find.byKey(const ValueKey('reader-catalogue-sidebar'));
    expect(sidebar, findsOneWidget);
    expect(find.byType(ReaderCatalogue), findsOneWidget);
    var controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugBookLayout!.count, 1);
    expect(controller.debugPagination!.size.width, closeTo(640, .5));
    final before = state.positionFor(_book.id)!;
    expect(before.chapter, 0);
    expect(before.paragraphIndex, isNotNull);

    // Collapse the sidebar: the wider window becomes a two-page spread.
    await tester.tap(find.byKey(const ValueKey('reader-catalogue-close')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(sidebar, findsNothing);
    expect(find.byType(ReaderCatalogue), findsNothing);
    controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugBookLayout!.count, 2);
    final collapsed = state.positionFor(_book.id)!;
    expect(collapsed.chapter, before.chapter);
    expect(collapsed.paragraphIndex, before.paragraphIndex);
    expect(collapsed.textOffset, before.textOffset);

    // Expand again from the dock: the single column is restored at the anchor.
    await tester.tap(find.byKey(const ValueKey('reader-catalogue-entry')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    expect(find.byType(ReaderCatalogue), findsOneWidget);
    controller = _paged(tester);
    expect(controller.ready, isTrue);
    expect(controller.debugBookLayout!.count, 1);
    final expanded = state.positionFor(_book.id)!;
    expect(expanded.chapter, before.chapter);
    expect(expanded.paragraphIndex, before.paragraphIndex);
    expect(expanded.textOffset, before.textOffset);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('sidebar chapter selection changes chapter and stays open', (
    tester,
  ) async {
    final state = await _open(tester, const Size(1280, 800));
    final sidebar = find.byKey(const ValueKey('reader-catalogue-sidebar'));
    expect(sidebar, findsOneWidget);
    final target = find.byKey(const ValueKey('reader-chapter-1'));
    expect(target, findsOneWidget);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    expect(state.positionFor(_book.id)!.chapter, 1);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('narrow windows keep the catalogue in a modal sheet', (
    tester,
  ) async {
    await _open(tester, const Size(360, 800));
    expect(
      find.byKey(const ValueKey('reader-catalogue-sidebar')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('reader-catalogue-entry')));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderCatalogue), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reader-catalogue-sidebar')),
      findsNothing,
    );
    expect(find.bySemanticsLabel('收起目录'), findsNothing);
    expect(find.bySemanticsLabel('关闭目录'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reader-catalogue-close')));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderCatalogue), findsNothing);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
