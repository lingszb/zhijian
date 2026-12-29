import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/reading_widget_cards.dart';
import 'package:wenku8_flutter/reading_widget_design.dart';
import 'package:wenku8_flutter/reading_widget_reference.dart';
import 'package:wenku8_flutter/reading_widget_snapshot.dart';

ReadingWidgetSnapshot _snapshot({required bool details}) {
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
    currentBook: const ReadingWidgetCurrentBook(title: '春日', chapter: '第二章'),
    showBookDetails: details,
    design: ReadingWidgetDesign.desk,
  );
}

void main() {
  test('desk design stays compatible with saved card configs', () {
    expect(ReadingWidgetDesign.fromId('desk'), ReadingWidgetDesign.desk);
    expect(ReadingWidgetDesign.fromId('focus'), ReadingWidgetDesign.focus);
    expect(ReadingWidgetCards.designs, contains(ReadingWidgetDesign.desk));
    final card = ReadingWidgetCardConfig.fromJson({
      'id': 'focus',
      'design': 'focus',
      'skin': 'seasons',
      'appearance': 'system',
      'showBookDetails': false,
    });
    expect(card?.design, ReadingWidgetDesign.focus);
    expect(ReadingWidgetDesign.fromId(null), ReadingWidgetDesign.classic);
    expect(ReadingWidgetDesign.fromId('classic'), ReadingWidgetDesign.classic);
    expect(ReadingWidgetDesign.fromId('legacy'), ReadingWidgetDesign.classic);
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
              data: _snapshot(details: true),
              size: ReadingDesktopSize.large,
              brightness: Brightness.light,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel(RegExp('继续阅读 春日')), findsOneWidget);
      semantics.dispose();
    },
  );
}
