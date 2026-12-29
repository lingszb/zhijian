import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/reading_widget_cards.dart';
import 'package:wenku8_flutter/reading_widget_design.dart';
import 'package:wenku8_flutter/reading_widget_reference.dart';
import 'package:wenku8_flutter/reading_widget_skin.dart';
import 'package:wenku8_flutter/reading_widget_snapshot.dart';

ReadingWidgetSnapshot _snapshot({
  required bool details,
  ReadingWidgetDesign design = ReadingWidgetDesign.desk,
  ReadingWidgetCurrentBook? currentBook = const ReadingWidgetCurrentBook(
    title: '春日',
    chapter: '第二章',
  ),
  ReadingWidgetCompletion? latestCompletion,
  ReadingWidgetSkin skin = ReadingWidgetSkin.original,
}) {
  final day = DateTime(2026, 12, 8);
  return ReadingWidgetSnapshot(
    generatedAt: day,
    localDay: day,
    verifiedTotalSeconds: 3600,
    verifiedTodaySeconds: 900,
    qualifiedStreakDays: 4,
    week: [
      for (var i = 0; i < 7; i++)
        ReadingWidgetDay(date: DateTime(2026, 12, 2 + i), verifiedSeconds: 600),
    ],
    currentBook: currentBook,
    latestCompletion: latestCompletion,
    showBookDetails: details,
    design: design,
    skin: skin,
  );
}

void main() {
  test('desk design stays compatible with saved card configs', () {
    expect(ReadingWidgetDesign.fromId('desk'), ReadingWidgetDesign.desk);
    expect(ReadingWidgetDesign.fromId('focus'), ReadingWidgetDesign.focus);
    expect(ReadingWidgetCards.designs, contains(ReadingWidgetDesign.desk));
    for (final legacyId in [
      'focus',
      'week',
      'calendar',
      'memory',
      'quote',
      'desk',
    ]) {
      final card = ReadingWidgetCardConfig.fromJson({
        'id': legacyId,
        'design': legacyId,
        'skin': 'seasons',
        'appearance': 'system',
        'showBookDetails': false,
      });
      expect(card?.id, legacyId);
      expect(card?.design.name, legacyId);
    }
    expect(ReadingWidgetDesign.fromId(null), ReadingWidgetDesign.classic);
    expect(ReadingWidgetDesign.fromId('classic'), ReadingWidgetDesign.classic);
    expect(ReadingWidgetDesign.fromId('legacy'), ReadingWidgetDesign.classic);
  });

  test('unified route contract matches resume and privacy rules', () {
    expect(
      ReadingWidgetDesign.desk.route(
        isLarge: false,
        showBookDetails: true,
        hasCurrentBook: true,
      ),
      'continue',
    );
    expect(
      ReadingWidgetDesign.desk.route(
        isLarge: true,
        showBookDetails: false,
        hasCurrentBook: true,
      ),
      'statistics',
    );
    expect(
      ReadingWidgetDesign.desk.route(
        isLarge: true,
        showBookDetails: true,
        hasCurrentBook: false,
      ),
      'statistics',
    );
    expect(
      ReadingWidgetDesign.focus.route(
        isLarge: true,
        showBookDetails: true,
        hasCurrentBook: true,
      ),
      'statistics',
    );
    expect(
      ReadingWidgetDesign.focus.showsResumeAction(
        isLarge: true,
        showBookDetails: true,
        hasCurrentBook: true,
      ),
      isTrue,
    );
    expect(
      ReadingWidgetDesign.focus.showsResumeAction(
        isLarge: false,
        showBookDetails: true,
        hasCurrentBook: true,
      ),
      isFalse,
    );
    expect(
      ReadingWidgetDesign.focus.showsResumeAction(
        isLarge: true,
        showBookDetails: false,
        hasCurrentBook: true,
      ),
      isFalse,
    );
    expect(
      ReadingWidgetDesign.memory.route(
        isLarge: false,
        showBookDetails: false,
        hasCurrentBook: false,
      ),
      'moments',
    );
    expect(
      ReadingWidgetDesign.quote.route(
        isLarge: false,
        showBookDetails: false,
        hasCurrentBook: false,
      ),
      'excerpts',
    );
    expect(
      ReadingWidgetDesign.classic.route(
        isLarge: true,
        showBookDetails: false,
        hasCurrentBook: false,
      ),
      'moments',
    );
    expect(
      ReadingWidgetDesign.classic.route(
        isLarge: false,
        showBookDetails: false,
        hasCurrentBook: false,
      ),
      'statistics',
    );
    for (final design in [
      ReadingWidgetDesign.week,
      ReadingWidgetDesign.calendar,
      ReadingWidgetDesign.memory,
      ReadingWidgetDesign.quote,
      ReadingWidgetDesign.classic,
    ]) {
      expect(
        design.canContinue(showBookDetails: true, hasCurrentBook: true),
        isFalse,
      );
      expect(
        design.showsResumeAction(
          isLarge: true,
          showBookDetails: true,
          hasCurrentBook: true,
        ),
        isFalse,
      );
    }
  });

  test('skin contract and legacy prefs stay aligned across Dart and Kotlin', () {
    expect(
      ReadingWidgetSkin.values.map((s) => s.id),
      containsAll(['original', 'seasons', 'paper', 'night', 'ink']),
    );
    expect(ReadingWidgetSkin.fromId('ink'), ReadingWidgetSkin.ink);
    expect(ReadingWidgetSkin.fromId('unknown'), ReadingWidgetSkin.original);

    final contentKt = File(
      'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetContent.kt',
    ).readAsStringSync();
    final skinKt = File(
      'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetSkin.kt',
    ).readAsStringSync();
    final cardsKt = File(
      'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetCards.kt',
    ).readAsStringSync();
    final pluginKt = File(
      'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetsPlugin.kt',
    ).readAsStringSync();
    final controllerDart = File(
      'lib/reading_widget_controller.dart',
    ).readAsStringSync();
    final cardsDart = File('lib/reading_widget_cards.dart').readAsStringSync();

    for (final id in ['seasons', 'archive', 'night', 'film', 'paper', 'ink']) {
      expect(contentKt, contains('"$id"'));
    }
    expect(skinKt, contains('"ink"'));
    expect(skinKt, contains('"archive"'));
    expect(skinKt, contains('"film"'));

    // Both bound cards and native fallback share ReadingWidgetContent.route.
    expect(cardsKt, contains('ReadingWidgetContent.route('));
    expect(cardsKt, contains('ReadingWidgetContent.showsResumeAction('));
    expect(
      cardsKt,
      contains('if (showBookDetails) quote?.optString("source")'),
    );
    expect(pluginKt, contains('ReadingWidgetContent.route('));

    // Legacy preference and binding keys remain readable.
    expect(cardsKt, contains('binding_\$id'));
    expect(cardsKt, contains('quote_\$id'));
    expect(pluginKt, contains('reading_widgets_v1'));
    for (final key in [
      'reading_widgets_palette_v1',
      'reading_widgets_theme_v1',
      'reading_widgets_book_details_v1',
      'reading_widgets_layout_v1',
      'reading_widgets_skin_v1',
    ]) {
      expect(controllerDart, contains(key));
    }
    expect(cardsDart, contains('reading_widgets_skin_v1'));
    expect(cardsDart, contains('reading_widgets_book_details_v1'));
  });

  test(
    'installed small medium and large widget providers keep their names',
    () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(manifest, contains('android:name=".ReadingSmallWidget"'));
      expect(manifest, contains('android:name=".ReadingMediumWidget"'));
      expect(manifest, contains('android:name=".ReadingLargeWidget"'));
      final snapshot = ReadingWidgetSnapshot(
        generatedAt: DateTime(2026, 12, 8),
        localDay: DateTime(2026, 12, 8),
        verifiedTotalSeconds: 3600,
        verifiedTodaySeconds: 900,
        qualifiedStreakDays: 4,
        week: [
          for (var i = 0; i < 7; i++)
            ReadingWidgetDay(
              date: DateTime(2026, 12, 2 + i),
              verifiedSeconds: 600,
            ),
        ],
      );
      expect(snapshot.design, ReadingWidgetDesign.classic);
      expect(snapshot.toJson()['layoutId'], 'classic');
    },
  );

  test('snapshot json redacts book details when hidden', () {
    final hidden = _snapshot(
      details: false,
      design: ReadingWidgetDesign.memory,
      latestCompletion: ReadingWidgetCompletion(
        completedAt: DateTime(2026, 12, 8),
        bookId: 42,
        title: '秘密书名',
        author: '作者甲',
        coverPath: '/tmp/cover.png',
      ),
    ).toJson();
    expect(hidden['currentBook'], isNull);
    final completion = hidden['latestCompletion'] as Map<String, Object?>;
    expect(completion['bookId'], isNull);
    expect(completion['title'], isNull);
    expect(completion['author'], isNull);
    expect(completion['coverPath'], isNull);
  });

  testWidgets(
    'desk card shows resume and stats without leaking a private title',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingDesktopCard(
              data: _snapshot(details: false),
              size: ReadingDesktopSize.medium,
              brightness: Brightness.light,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('今日阅读')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('春日')), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingDesktopCard(
              data: _snapshot(details: true, currentBook: null),
              size: ReadingDesktopSize.medium,
              brightness: Brightness.light,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('今日阅读')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('继续阅读')), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingDesktopCard(
              data: _snapshot(details: true),
              size: ReadingDesktopSize.large,
              brightness: Brightness.light,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('继续阅读 春日')), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingDesktopCard(
              data: _snapshot(
                details: false,
                design: ReadingWidgetDesign.quote,
              ),
              size: ReadingDesktopSize.medium,
              brightness: Brightness.light,
              quoteText: '晚风吹过书页',
              quoteSource: '秘密书名 · 第三章',
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('晚风吹过书页')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('秘密书名')), findsNothing);

      semantics.dispose();
    },
  );
}
