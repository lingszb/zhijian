import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/app_ui.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/local_book_media.dart';
import 'package:wenku8_flutter/local_books.dart';
import 'package:wenku8_flutter/offline_cache.dart';
import 'package:wenku8_flutter/offline_repository.dart';
import 'package:wenku8_flutter/pages.dart';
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

final _tinyCoverPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAIAAAA2iEnWAAAAFElEQVR4nGOUD6hgYGBgYgADKAUAESAA7c/6xDcAAAAASUVORK5CYII=',
);

Future<void> _recordDays(
  LibraryState state,
  int id,
  String title,
  List<DateTime> days,
) async {
  await state.rememberNovel(_book(id, title));
  for (final day in days) {
    await state.readingActivity.recordInterval(
      bookId: id,
      startedAt: DateTime(day.year, day.month, day.day, 20),
      elapsed: const Duration(minutes: 10),
    );
  }
}

Future<void> _pumpRecap(
  WidgetTester tester,
  LibraryState state,
  DateTime now, {
  TransitionBuilder? builder,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      builder: builder,
      home: ReadingYearRecapPage(
        state: state,
        repository: const DemoNovelRepository(),
        now: now,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _recapTitle(String text) => find.descendant(
  of: find.byKey(const ValueKey('year-recap-title')),
  matching: find.text(text),
);

/// Lets real IO and engine image decoding finish between fake-async frames.
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int attempts = 100,
}) async {
  for (var i = 0; i < attempts; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsOneWidget);
}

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

  testWidgets(
    'year recap without records shows the empty state and invents nothing',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      await _pumpRecap(tester, state, DateTime(2026, 3, 1));
      expect(find.text('2026 阅读回顾'), findsOneWidget);
      expect(find.text('本年还没有可展示的阅读记录。'), findsOneWidget);
      expect(find.textContaining('不含推测补全'), findsNothing);
      expect(find.byType(NovelCover, skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('year-recap-deck')), findsNothing);
      expect(find.byKey(const ValueKey('year-recap-revisit')), findsNothing);
      expect(find.text('打开这本书'), findsNothing);
      expect(find.byKey(const ValueKey('year-recap-year-2025')), findsNothing);
      await tester.scrollUntilVisible(find.text('阅读书目'), 200);
      await tester.pumpAndSettle();
      expect(find.text('阅读时长'), findsOneWidget);
      expect(find.text('0 秒'), findsOneWidget);
      expect(find.text('活跃天数'), findsOneWidget);
      expect(find.text('0 天'), findsOneWidget);
      expect(find.text('阅读书目'), findsOneWidget);
      expect(find.text('0 本'), findsOneWidget);
      expect(find.text('未记录'), findsNWidgets(2));
      await tester.scrollUntilVisible(
        find.text('打开一本书并停留阅读后，这里会按真实记录汇总。'),
        200,
      );
      expect(find.text('打开一本书并停留阅读后，这里会按真实记录汇总。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'year recap keeps an empty current year separate from recorded years',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      await _recordDays(state, 71, '旧年', [DateTime(2025, 8, 8)]);
      await _pumpRecap(tester, state, DateTime(2026, 3, 1));
      expect(find.text('2026 阅读回顾'), findsOneWidget);
      expect(find.text('本年还没有可展示的阅读记录。'), findsOneWidget);
      expect(find.textContaining('旧年', skipOffstage: false), findsNothing);
      expect(find.byType(NovelCover, skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('year-recap-deck')), findsNothing);
      expect(
        find.byKey(const ValueKey('year-recap-year-2025')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('year-recap-year-2025')));
      await tester.pumpAndSettle();
      expect(find.text('2025 阅读回顾'), findsOneWidget);
      expect(find.text('以下内容来自本年已记录的阅读，不含推测补全。'), findsOneWidget);
      expect(find.textContaining('旧年'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'year recap cover and featured entry resume through ReaderLoaderPage',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      final book = demoNovels.first;
      await state.rememberNovel(book);
      await state.readingActivity.recordInterval(
        bookId: book.id,
        startedAt: DateTime(2026, 2, 1, 20),
        elapsed: const Duration(minutes: 12),
      );
      await state.readingActivity.recordInterval(
        bookId: book.id,
        startedAt: DateTime(2026, 2, 2, 20),
        elapsed: const Duration(minutes: 8),
      );
      await state.savePosition(
        novel: book,
        chapter: 1,
        offset: .37,
        maximum: 1,
        width: 390,
      );
      await _pumpRecap(tester, state, DateTime(2026, 2, 2));
      final recap = ReadingYearRecap(
        state: state,
        repository: const DemoNovelRepository(),
        now: DateTime(2026, 2, 2),
      );
      expect(recap.featured?.book?.id, book.id);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-deck')),
        200,
      );
      await tester.pumpAndSettle();
      final deck = tester.getRect(
        find.byKey(const ValueKey('year-recap-deck')),
      );
      await tester.tapAt(deck.center);
      await tester.pumpAndSettle();
      expect(find.byType(ReaderLoaderPage), findsOneWidget);
      expect(
        tester.widget<ReaderLoaderPage>(find.byType(ReaderLoaderPage)).novel.id,
        book.id,
      );
      expect(find.byType(ReaderPage), findsOneWidget);
      expect(
        tester.widget<ReaderPage>(find.byType(ReaderPage)).initialChapter,
        1,
      );
      Navigator.of(tester.element(find.byType(ReaderLoaderPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ReaderLoaderPage), findsNothing);
      expect(find.text('2026 阅读回顾'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-revisit')),
        200,
      );
      await tester.pumpAndSettle();
      expect(find.text('继续阅读《${book.title}》'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('year-recap-revisit')));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderLoaderPage), findsOneWidget);
      expect(
        tester.widget<ReaderLoaderPage>(find.byType(ReaderLoaderPage)).novel.id,
        book.id,
      );
      expect(find.byType(ReaderPage), findsOneWidget);
      expect(
        tester.widget<ReaderPage>(find.byType(ReaderPage)).initialChapter,
        1,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('continuous cover drag moves adjacent covers on one coordinate', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await _recordDays(state, 101, '冬雪', [
      DateTime(2026, 10, 1),
      DateTime(2026, 10, 2),
      DateTime(2026, 10, 3),
    ]);
    await _recordDays(state, 102, '秋声', [
      DateTime(2026, 10, 4),
      DateTime(2026, 10, 5),
    ]);
    await _recordDays(state, 103, '春日', [DateTime(2026, 10, 6)]);
    await _pumpRecap(tester, state, DateTime(2026, 10, 6));
    final deckFinder = find.byKey(const ValueKey('year-recap-deck'));
    await tester.scrollUntilVisible(deckFinder, 200);
    await tester.pumpAndSettle();
    final deck = tester.getRect(deckFinder);
    Finder cover(int id) => find.byKey(ValueKey('year-recap-cover-$id'));
    final restA = tester.getCenter(cover(101));
    final restB = tester.getCenter(cover(102));
    final stride = restB.dx - restA.dx;
    expect(restA.dx, closeTo(deck.center.dx, .5));
    expect(stride, greaterThan(120));
    final gesture = await tester.startGesture(deck.center);
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    expect(tester.getCenter(cover(101)).dx - restA.dx, closeTo(0, .5));
    expect(tester.getCenter(cover(102)).dx - restB.dx, closeTo(0, .5));
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(tester.getCenter(cover(101)).dx - restA.dx, closeTo(-60, .5));
    expect(tester.getCenter(cover(102)).dx - restB.dx, closeTo(-60, .5));
    final spaced = tester.getCenter(cover(103));
    expect(spaced.dx - tester.getCenter(cover(102)).dx, closeTo(stride, .5));
    final before = {
      for (final id in const [101, 102, 103]) id: tester.getCenter(cover(id)),
    };
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    for (final id in const [101, 102]) {
      expect(
        tester.getCenter(cover(id)).dx - before[id]!.dx,
        closeTo(25, .5),
        reason: 'cover $id',
      );
    }
    expect(find.byKey(const ValueKey('year-recap-cover-103')), findsNothing);
    expect(
      tester.getCenter(cover(102)).dx - tester.getCenter(cover(101)).dx,
      closeTo(stride, .5),
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(cover(101)).dx, closeTo(deck.center.dx, 12));
    expect(_recapTitle('冬雪'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'quick reverse settles on the release cover without a misplaced neighbour',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      await _recordDays(state, 101, '冬雪', [
        DateTime(2026, 10, 1),
        DateTime(2026, 10, 2),
        DateTime(2026, 10, 3),
      ]);
      await _recordDays(state, 102, '秋声', [
        DateTime(2026, 10, 4),
        DateTime(2026, 10, 5),
      ]);
      await _recordDays(state, 103, '春日', [DateTime(2026, 10, 6)]);
      await _pumpRecap(tester, state, DateTime(2026, 10, 6));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-next')),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-recap-next')));
      await tester.pumpAndSettle();
      final deckFinder = find.byKey(const ValueKey('year-recap-deck'));
      await tester.scrollUntilVisible(deckFinder, 200);
      await tester.pumpAndSettle();
      final deck = tester.getRect(deckFinder);
      Finder cover(int id) => find.byKey(ValueKey('year-recap-cover-$id'));
      expect(_recapTitle('秋声'), findsOneWidget);
      final gesture = await tester.startGesture(deck.center);
      await gesture.moveBy(
        const Offset(-70, 0),
        timeStamp: const Duration(milliseconds: 16),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(
        const Offset(-70, 0),
        timeStamp: const Duration(milliseconds: 32),
      );
      await tester.pump(const Duration(milliseconds: 140));
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 176),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 192),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 208),
      );
      await gesture.up(timeStamp: const Duration(milliseconds: 224));
      final next = cover(103);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getCenter(next).dx,
          greaterThan(deck.center.dx),
          reason: 'frame $frame',
        );
      }
      await tester.pumpAndSettle();
      expect(_recapTitle('秋声'), findsOneWidget);
      expect(tester.getCenter(cover(102)).dx, closeTo(deck.center.dx, 12));
      expect(tester.getCenter(next).dx, greaterThan(deck.center.dx));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cover drag taken over mid spring keeps its current book', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await _recordDays(state, 101, '冬雪', [
      DateTime(2026, 10, 1),
      DateTime(2026, 10, 2),
      DateTime(2026, 10, 3),
    ]);
    await _recordDays(state, 102, '秋声', [
      DateTime(2026, 10, 4),
      DateTime(2026, 10, 5),
    ]);
    await _recordDays(state, 103, '春日', [DateTime(2026, 10, 6)]);
    await _pumpRecap(tester, state, DateTime(2026, 10, 6));
    final deckFinder = find.byKey(const ValueKey('year-recap-deck'));
    await tester.scrollUntilVisible(deckFinder, 200);
    await tester.pumpAndSettle();
    final deck = tester.getRect(deckFinder);
    Finder cover(int id) => find.byKey(ValueKey('year-recap-cover-$id'));
    final stride =
        tester.getCenter(cover(102)).dx - tester.getCenter(cover(101)).dx;
    double pageNow() =>
        1 - (tester.getCenter(cover(102)).dx - deck.center.dx) / stride;
    final first = await tester.startGesture(deck.center);
    await first.moveBy(const Offset(-70, 0));
    await tester.pump();
    await first.moveBy(const Offset(-70, 0));
    await tester.pump();
    await first.up();
    var frames = 0;
    while (pageNow() < 0.86 && frames < 60) {
      await tester.pump(const Duration(milliseconds: 8));
      frames++;
    }
    expect(pageNow(), inInclusiveRange(0.86, 0.94));
    expect(_recapTitle('秋声'), findsOneWidget);
    final second = await tester.startGesture(deck.center);
    await second.moveBy(const Offset(80, 0));
    await tester.pump();
    await second.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(pageNow(), greaterThan(0.5));
    expect(pageNow(), lessThan(0.78));
    expect(_recapTitle('秋声'), findsOneWidget);
    await second.up();
    await tester.pumpAndSettle();
    expect(_recapTitle('秋声'), findsOneWidget);
    expect(_recapTitle('冬雪'), findsNothing);
    expect(tester.getCenter(cover(102)).dx, closeTo(deck.center.dx, 12));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reduced motion cancel keeps the cover and a short flick still switches',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      await state.setReduceMotion(true);
      await _recordDays(state, 51, '春日', [DateTime(2026, 6, 1)]);
      await _recordDays(state, 52, '夏夜', [
        DateTime(2026, 6, 2),
        DateTime(2026, 6, 3),
      ]);
      await _pumpRecap(tester, state, DateTime(2026, 6, 3));
      final deckFinder = find.byKey(const ValueKey('year-recap-deck'));
      await tester.scrollUntilVisible(deckFinder, 200);
      await tester.pumpAndSettle();
      final deck = tester.getRect(deckFinder);
      Finder cover(int id) => find.byKey(ValueKey('year-recap-cover-$id'));
      expect(_recapTitle('夏夜'), findsOneWidget);
      final gesture = await tester.startGesture(deck.center);
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      expect(tester.getCenter(cover(52)).dx, closeTo(deck.center.dx, .5));
      expect(_recapTitle('夏夜'), findsOneWidget);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(_recapTitle('夏夜'), findsOneWidget);
      expect(tester.getCenter(cover(52)).dx, closeTo(deck.center.dx, 12));
      await tester.fling(deckFinder, const Offset(-60, 0), 1200);
      await tester.pump();
      expect(_recapTitle('春日'), findsOneWidget);
      expect(tester.getCenter(cover(51)).dx, closeTo(deck.center.dx, 12));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'system reduced motion switches covers immediately by button and swipe',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      await _recordDays(state, 111, '冬雪', [
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 2),
        DateTime(2026, 11, 3),
      ]);
      await _recordDays(state, 112, '秋声', [
        DateTime(2026, 11, 4),
        DateTime(2026, 11, 5),
      ]);
      await _recordDays(state, 113, '春日', [DateTime(2026, 11, 6)]);
      await _pumpRecap(
        tester,
        state,
        DateTime(2026, 11, 6),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      );
      Finder cover(int id) => find.byKey(ValueKey('year-recap-cover-$id'));
      expect(_recapTitle('冬雪'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-next')),
        200,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-recap-next')));
      await tester.pump();
      expect(_recapTitle('秋声'), findsOneWidget);
      var deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
      expect(tester.getCenter(cover(112)).dx, closeTo(deck.center.dx, 12));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-deck')),
        200,
      );
      await tester.pumpAndSettle();
      deck = tester.getRect(find.byKey(const ValueKey('year-recap-deck')));
      await tester.fling(
        find.byKey(const ValueKey('year-recap-deck')),
        const Offset(-60, 0),
        1200,
      );
      await tester.pump();
      expect(_recapTitle('春日'), findsOneWidget);
      expect(tester.getCenter(cover(113)).dx, closeTo(deck.center.dx, 12));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('adjacent covers are capped and decode at the bounded width', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    final root = Directory.systemTemp.createTempSync('recap-covers-');
    final previousRoot = LocalBookMedia.root;
    LocalBookMedia.root = root;
    addTearDown(() {
      LocalBookMedia.root = previousRoot;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1170, 2532);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final ids = [for (var i = 0; i < 5; i++) 0x60000000 + i + 1];
    final books = <Novel>[];
    for (var i = 0; i < ids.length; i++) {
      final id = ids[i];
      final directory = Directory('${root.path}/$id')
        ..createSync(recursive: true);
      File('${directory.path}/cover.png').writeAsBytesSync(_tinyCoverPng);
      final book = Novel(
        id: id,
        title: '封面${i + 1}',
        author: '作者',
        genre: '',
        summary: '',
        colors: const [Color(0xffd8c7a3), Color(0xff6b5a3e)],
        coverUrl: 'wenku-local://$id/cover.png',
        chapters: [NovelChapter('第一章', '', id: i + 1)],
      );
      books.add(book);
      await state.rememberNovel(book);
      await state.readingActivity.recordInterval(
        bookId: id,
        startedAt: DateTime(2026, 4, i + 1, 20),
        elapsed: const Duration(minutes: 10),
      );
    }
    await tester.runAsync(() async {
      for (final book in books) {
        await LocalBookMedia.loadCover(book.coverUrl!);
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 4, 5),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final deck = find.byKey(const ValueKey('year-recap-deck'));
    await tester.scrollUntilVisible(deck, 200);
    await tester.pumpAndSettle();
    Finder covers() =>
        find.descendant(of: deck, matching: find.byType(NovelCover));
    Finder images() => find.descendant(of: deck, matching: find.byType(Image));
    void expectDecodeWidth() {
      final widgets = tester.widgetList<Image>(images()).toList();
      expect(widgets, isNotEmpty);
      for (final image in widgets) {
        expect(image.image, isA<ResizeImage>());
        expect(
          (image.image as ResizeImage).width,
          novelCoverDecodeWidth(132, 3),
        );
      }
    }

    expect(novelCoverDecodeWidth(132, 3), 396);
    expect(novelCoverDecodeWidth(132, 12), 1536);
    expect(covers(), findsNWidgets(2));
    expect(find.byKey(ValueKey('year-recap-cover-${ids[0]}')), findsOneWidget);
    expect(find.byKey(ValueKey('year-recap-cover-${ids[1]}')), findsOneWidget);
    expect(find.byKey(ValueKey('year-recap-cover-${ids[2]}')), findsNothing);
    expect(images(), findsNWidgets(2));
    expectDecodeWidth();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(deck, 200);
    await tester.pumpAndSettle();
    expect(covers(), findsNWidgets(3));
    expect(find.byKey(ValueKey('year-recap-cover-${ids[3]}')), findsNothing);
    expectDecodeWidth();
    final gesture = await tester.startGesture(tester.getCenter(deck));
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-74, 0));
    await tester.pump();
    expect(covers(), findsNWidgets(4));
    expect(find.byKey(ValueKey('year-recap-cover-${ids[4]}')), findsNothing);
    expectDecodeWidth();
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(covers(), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fold resize round trip keeps selected year chip and cover', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await LibraryState.load();
    addTearDown(state.dispose);
    await _recordDays(state, 201, '冬雪', [
      DateTime(2025, 10, 1),
      DateTime(2025, 10, 2),
      DateTime(2025, 10, 3),
    ]);
    await _recordDays(state, 202, '秋声', [
      DateTime(2025, 10, 4),
      DateTime(2025, 10, 5),
    ]);
    await _recordDays(state, 203, '春日', [DateTime(2025, 10, 6)]);
    await _recordDays(state, 204, '今年', [DateTime(2026, 2, 1)]);
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingYearRecapPage(
          state: state,
          repository: const DemoNovelRepository(),
          now: DateTime(2026, 2, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('year-recap-year-2025')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('year-recap-next')),
      200,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('year-recap-next')));
    await tester.pumpAndSettle();

    Future<void> expectSelection(Size size) async {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      expect(tester.takeException(), isNull, reason: label);
      expect(find.text('2025 阅读回顾'), findsOneWidget, reason: label);
      // Tapping the next-cover button scrolled the deck into view, so the
      // lazy list may have released the year chips above the viewport.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-year-2025')),
        -200,
      );
      await tester.pumpAndSettle();
      final chip2025 = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey('year-recap-year-2025')),
      );
      final chip2026 = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey('year-recap-year-2026')),
      );
      expect(chip2025.selected, isTrue, reason: label);
      expect(chip2026.selected, isFalse, reason: label);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-title')),
        200,
      );
      await tester.pumpAndSettle();
      expect(_recapTitle('秋声'), findsOneWidget, reason: label);
      expect(find.text('2 / 3'), findsOneWidget, reason: label);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('year-recap-deck')),
        -200,
      );
      await tester.pumpAndSettle();
      final deck = tester.getRect(
        find.byKey(const ValueKey('year-recap-deck')),
      );
      expect(
        (tester
                    .getCenter(
                      find.byKey(const ValueKey('year-recap-cover-202')),
                    )
                    .dx -
                deck.center.dx)
            .abs(),
        lessThan(12),
        reason: label,
      );
      expect(tester.takeException(), isNull, reason: label);
    }

    await expectSelection(const Size(360, 800));
    for (final size in const [Size(840, 900), Size(360, 800)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      await expectSelection(size);
    }
  });

  testWidgets(
    'failed coverUrl falls back to text cover without blanking or throwing',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      final root = Directory.systemTemp.createTempSync('recap-bad-cover-');
      final previousRoot = LocalBookMedia.root;
      LocalBookMedia.root = root;
      addTearDown(() {
        LocalBookMedia.root = previousRoot;
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      const missingId = 0x60000101;
      const corruptId = 0x60000102;
      final corruptDir = Directory('${root.path}/$corruptId')
        ..createSync(recursive: true);
      File('${corruptDir.path}/cover.png').writeAsBytesSync(const [0, 1, 2, 3]);
      final missingBook = Novel(
        id: missingId,
        title: '缺失封面书',
        author: '作者甲',
        genre: '',
        summary: '',
        colors: const [Color(0xffd8c7a3), Color(0xff6b5a3e)],
        coverUrl: 'wenku-local://$missingId/missing.png',
        chapters: [NovelChapter('第一章', '', id: 1)],
      );
      final corruptBook = Novel(
        id: corruptId,
        title: '损坏封面书',
        author: '作者乙',
        genre: '',
        summary: '',
        colors: const [Color(0xff6b5a3e), Color(0xff3e3124)],
        coverUrl: 'wenku-local://$corruptId/cover.png',
        chapters: [NovelChapter('第一章', '', id: 2)],
      );
      await state.rememberNovel(missingBook);
      await state.rememberNovel(corruptBook);
      await state.readingActivity.recordInterval(
        bookId: missingId,
        startedAt: DateTime(2026, 5, 1, 20),
        elapsed: const Duration(minutes: 10),
      );
      await state.readingActivity.recordInterval(
        bookId: missingId,
        startedAt: DateTime(2026, 5, 2, 20),
        elapsed: const Duration(minutes: 10),
      );
      await state.readingActivity.recordInterval(
        bookId: corruptId,
        startedAt: DateTime(2026, 5, 3, 20),
        elapsed: const Duration(minutes: 10),
      );
      await _pumpRecap(tester, state, DateTime(2026, 5, 3));
      final missingCover = find.byKey(
        const ValueKey('year-recap-cover-$missingId'),
      );
      final corruptCover = find.byKey(
        const ValueKey('year-recap-cover-$corruptId'),
      );
      expect(missingCover, findsOneWidget);
      expect(corruptCover, findsOneWidget);
      final missingFallback = find.descendant(
        of: missingCover,
        matching: find.text('缺失封面书'),
      );
      final corruptFallback = find.descendant(
        of: corruptCover,
        matching: find.text('损坏封面书'),
      );
      await _pumpUntilFound(tester, missingFallback);
      await _pumpUntilFound(tester, corruptFallback);
      expect(
        find.descendant(of: missingCover, matching: find.text('缺失封面书')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: missingCover, matching: find.text('作者甲')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: corruptCover, matching: find.text('损坏封面书')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: corruptCover, matching: find.text('作者乙')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'opening a book removed from the current library shows feedback instead of opening',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await LibraryState.load();
      addTearDown(state.dispose);
      final root = Directory.systemTemp.createTempSync('recap-removed-book-');
      final cacheRoot = Directory('${root.path}-cache');
      final store = LocalBookStore(root);
      final repository = OfflineNovelRepository(
        cache: OfflineCacheStore(cacheRoot),
        local: store,
      );
      addTearDown(() {
        repository.dispose();
        store.dispose();
        if (root.existsSync()) root.deleteSync(recursive: true);
        if (cacheRoot.existsSync()) cacheRoot.deleteSync(recursive: true);
      });
      late Novel imported;
      await tester.runAsync(() async {
        imported = await store.import(
          LocalBookInput('已移除.txt', utf8.encode('第一章\n\n测试正文内容。')),
        );
      });
      await state.readingActivity.recordInterval(
        bookId: imported.id,
        startedAt: DateTime(2026, 6, 1, 20),
        elapsed: const Duration(minutes: 10),
      );
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: ReadingYearRecapPage(
            state: state,
            repository: repository,
            now: DateTime(2026, 6, 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_recapTitle(imported.title), findsOneWidget);
      await tester.runAsync(() async {
        await store.remove(imported.id);
      });
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('year-recap-deck')));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderLoaderPage), findsNothing);
      expect(find.text('这本书已不在当前书库，无法打开'), findsOneWidget);
      expect(state.cachedNovel(imported.id), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
