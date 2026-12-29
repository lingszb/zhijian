import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/app_ui.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/reading_report_page.dart';
import 'package:wenku8_flutter/reading_statistics_page.dart';
import 'package:wenku8_flutter/reading_year_recap.dart';
import 'package:wenku8_flutter/reading_year_recap_page.dart';

Novel _book(int id, String title) => Novel(
  id: id,
  title: title,
  author: '作者$id',
  genre: '',
  summary: '',
  colors: const [Color(0xffd8c7a3), Color(0xff6b5a3e)],
  chapters: [NovelChapter('第一章', '', id: 1)],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('year recap uses only the selected calendar year', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(11, '春日'));
    await state.rememberNovel(_book(12, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 11,
      startedAt: DateTime(2025, 12, 31, 21),
      elapsed: const Duration(minutes: 40),
    );
    await state.readingActivity.recordInterval(
      bookId: 11,
      startedAt: DateTime(2026, 1, 2, 21),
      elapsed: const Duration(minutes: 12),
    );
    await state.readingActivity.recordInterval(
      bookId: 12,
      startedAt: DateTime(2026, 3, 8, 21),
      elapsed: const Duration(minutes: 18),
    );
    await state.readingActivity.recordInterval(
      bookId: 12,
      startedAt: DateTime(2026, 3, 9, 21),
      elapsed: const Duration(minutes: 6),
    );
    final recap = ReadingYearRecap(
      state: state,
      repository: const DemoNovelRepository(),
      now: DateTime(2026, 3, 9),
    );
    expect(recap.year, 2026);
    expect(recap.recordedSeconds, 36 * 60);
    expect(recap.bookCount, 2);
    expect(recap.books.map((book) => book.title), ['夏夜', '春日']);
    expect(recap.featured?.title, '夏夜');
    expect(recap.data.dates.first, DateTime(2026, 1, 1));
    expect(recap.data.dates.last, DateTime(2026, 3, 9));
    expect(recapYears(state, DateTime(2026, 3, 9)), [2026, 2025]);
    ReadingYearRecap recapFor(int year) => ReadingYearRecap(
      state: state,
      repository: const DemoNovelRepository(),
      now: DateTime(2027, 2),
      year: year,
    );
    expect(recapFor(2027).hasRecordedDays, isFalse);
    expect(() => recapFor(2028), throwsArgumentError);
  });

  testWidgets('year recap puts the cover story above yearly facts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(21, '春日'));
    await state.rememberNovel(_book(22, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 21,
      startedAt: DateTime(2026, 2, 1, 20),
      elapsed: const Duration(minutes: 10),
    );
    await state.readingActivity.recordInterval(
      bookId: 22,
      startedAt: DateTime(2026, 2, 2, 20),
      elapsed: const Duration(minutes: 25),
    );
    await state.readingActivity.recordInterval(
      bookId: 22,
      startedAt: DateTime(2026, 2, 3, 20),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 2, 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026 阅读回顾'), findsOneWidget);
    expect(find.text('夏夜'), findsWidgets);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('year-recap-deck'))).dy,
      lessThan(tester.getTopLeft(find.text('阅读时长')).dy),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-revisit')),
      200,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('year-recap-revisit')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pumpAndSettle();
    expect(find.text('春日'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-prev')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-prev')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('year-recap-title')), findsOneWidget);
    expect(find.text('夏夜'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('year recap cover drag advances to the next recorded book', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(31, '春日'));
    await state.rememberNovel(_book(32, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 31,
      startedAt: DateTime(2026, 4, 1, 20),
      elapsed: const Duration(minutes: 10),
    );
    await state.readingActivity.recordInterval(
      bookId: 32,
      startedAt: DateTime(2026, 4, 2, 20),
      elapsed: const Duration(minutes: 12),
    );
    await state.readingActivity.recordInterval(
      bookId: 32,
      startedAt: DateTime(2026, 4, 3, 20),
      elapsed: const Duration(minutes: 12),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 4, 4),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    await tester.fling(
      find.byKey(const ValueKey('year-recap-deck')),
      const Offset(-180, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('春日'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    for (final size in const [
      Size(600, 960),
      Size(720, 1080),
      Size(1080, 720),
      Size(840, 900),
      Size(360, 800),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: size.toString());
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('year-recap-title')),
          matching: find.text('春日'),
        ),
        findsOneWidget,
        reason: size.toString(),
      );
    }
  });

  testWidgets('cover spring keeps the next book on the incoming side', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(91, '春日'));
    await state.rememberNovel(_book(92, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 91,
      startedAt: DateTime(2026, 9, 1, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 92,
      startedAt: DateTime(2026, 9, 2, 20),
      elapsed: const Duration(minutes: 16),
    );
    await state.readingActivity.recordInterval(
      bookId: 92,
      startedAt: DateTime(2026, 9, 3, 20),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 9, 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    final deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    final incoming = find.byKey(const ValueKey('year-recap-cover-91'));
    expect(tester.getCenter(incoming).dx, greaterThan(deck.center.dx));
    final gesture = await tester.startGesture(deck.center);
    await gesture.moveBy(const Offset(-70, 0));
    await tester.pump();
    expect(
      tester.getCenter(incoming).dx,
      greaterThan(
        tester.getCenter(find.byKey(const ValueKey('year-recap-cover-92'))).dx,
      ),
    );
    await gesture.moveBy(const Offset(-80, 0));
    await gesture.up();
    await tester.pump();
    expect(tester.getCenter(incoming).dx, greaterThan(deck.center.dx - 24));
    await tester.pumpAndSettle();
    expect(
      (tester.getCenter(incoming).dx - deck.center.dx).abs(),
      lessThan(12),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('春日'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing covers keep the recorded title on the fallback face', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(41, '无封面'));
    await state.readingActivity.recordInterval(
      bookId: 41,
      startedAt: DateTime(2026, 5, 1, 20),
      elapsed: const Duration(minutes: 9),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 5, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NovelCover), findsWidgets);
    expect(find.text('无封面'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion swipe switches covers without travel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.setReduceMotion(true);
    await state.rememberNovel(_book(51, '春日'));
    await state.rememberNovel(_book(52, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 51,
      startedAt: DateTime(2026, 6, 1, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 52,
      startedAt: DateTime(2026, 6, 2, 20),
      elapsed: const Duration(minutes: 16),
    );
    await state.readingActivity.recordInterval(
      bookId: 52,
      startedAt: DateTime(2026, 6, 3, 20),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 6, 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    final deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    await tester.fling(
      find.byKey(const ValueKey('year-recap-deck')),
      const Offset(-180, 0),
      800,
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-title')),
      200,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('春日'),
      ),
      findsOneWidget,
    );
    expect(
      (tester.getCenter(find.byKey(const ValueKey('year-recap-cover-51'))).dx -
              deck.center.dx)
          .abs(),
      lessThan(12),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('春日'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled cover drag returns to the current book', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(61, '春日'));
    await state.rememberNovel(_book(62, '夏夜'));
    await state.readingActivity.recordInterval(
      bookId: 61,
      startedAt: DateTime(2026, 7, 1, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 62,
      startedAt: DateTime(2026, 7, 2, 20),
      elapsed: const Duration(minutes: 16),
    );
    await state.readingActivity.recordInterval(
      bookId: 62,
      startedAt: DateTime(2026, 7, 3, 20),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 7, 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('year-recap-deck'))),
    );
    await gesture.moveBy(const Offset(-90, 0));
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-title')),
      200,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('夏夜'),
      ),
      findsOneWidget,
    );
    final deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    expect(
      (tester.getCenter(find.byKey(const ValueKey('year-recap-cover-62'))).dx -
              deck.center.dx)
          .abs(),
      lessThan(12),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cover spring settles each book and cancel restores that cover', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(101, '冬雪'));
    await state.rememberNovel(_book(102, '秋声'));
    await state.rememberNovel(_book(103, '春日'));
    await state.readingActivity.recordInterval(
      bookId: 101,
      startedAt: DateTime(2026, 10, 1, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 101,
      startedAt: DateTime(2026, 10, 2, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 101,
      startedAt: DateTime(2026, 10, 3, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 102,
      startedAt: DateTime(2026, 10, 4, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 102,
      startedAt: DateTime(2026, 10, 5, 20),
      elapsed: const Duration(minutes: 8),
    );
    await state.readingActivity.recordInterval(
      bookId: 103,
      startedAt: DateTime(2026, 10, 6, 20),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 10, 6),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    var deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    expect(
      (tester.getCenter(find.byKey(const ValueKey('year-recap-cover-102'))).dx -
              deck.center.dx)
          .abs(),
      lessThan(12),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('秋声'),
      ),
      findsOneWidget,
    );
    final gesture = await tester.startGesture(deck.center);
    await gesture.moveBy(const Offset(-90, 0));
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();
    deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    expect(
      (tester.getCenter(find.byKey(const ValueKey('year-recap-cover-102'))).dx -
              deck.center.dx)
          .abs(),
      lessThan(12),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('秋声'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-deck')),
      200,
    );
    deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
    expect(
      (tester.getCenter(find.byKey(const ValueKey('year-recap-cover-103'))).dx -
              deck.center.dx)
          .abs(),
      lessThan(12),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('春日'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('supported years can be revisited from the recap', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(71, '旧年'));
    await state.rememberNovel(_book(72, '今年'));
    await state.readingActivity.recordInterval(
      bookId: 71,
      startedAt: DateTime(2025, 8, 8, 20),
      elapsed: const Duration(minutes: 20),
    );
    await state.readingActivity.recordInterval(
      bookId: 72,
      startedAt: DateTime(2026, 8, 8, 20),
      elapsed: const Duration(minutes: 11),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 8, 8),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('year-recap-year-2025')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('今年'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('year-recap-year-2025')));
    await tester.pumpAndSettle();
    expect(find.text('2025 阅读回顾'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('year-recap-title')),
        matching: find.text('旧年'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('statistics and report routes open the annual story', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(81, '春日'));
    await state.readingActivity.recordInterval(
      bookId: 81,
      startedAt: DateTime(2026, 1, 9, 12),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingStatisticsPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 1, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('statistics-year-recap-entry')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('statistics-make-report')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('statistics-year-recap-entry')));
    await tester.pumpAndSettle();
    expect(find.text('2026 阅读回顾'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('report route opens the annual story and keeps exports', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await state.rememberNovel(_book(82, '春日'));
    await state.readingActivity.recordInterval(
      bookId: 82,
      startedAt: DateTime(2026, 1, 9, 12),
      elapsed: const Duration(minutes: 8),
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingReportPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 1, 10),
          initialRange: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('report-year-recap')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('report-year-recap')));
    await tester.pumpAndSettle();
    expect(find.text('2026 阅读回顾'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('report-exports'),
        home: ReadingReportPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 1, 10),
          initialRange: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('report-save')),
      200,
    );
    expect(find.byKey(const ValueKey('report-save')), findsOneWidget);
    expect(find.byKey(const ValueKey('report-share')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
