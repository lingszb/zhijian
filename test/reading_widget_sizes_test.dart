import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/reading_widget_cards.dart';
import 'package:wenku8_flutter/reading_widget_controller.dart';
import 'package:wenku8_flutter/reading_widget_design.dart';
import 'package:wenku8_flutter/reading_widget_reference.dart';
import 'package:wenku8_flutter/reading_widget_skin.dart';
import 'package:wenku8_flutter/reading_widget_snapshot.dart';

const _privateTitle = '秘密春日';
const _privateChapter = '第三章';
const _privateCompletionTitle = '秘密完结书名';
const _privateQuoteSource = '秘密摘录来源 · 第四章';
const _quoteText = '晚风吹过安静的书页';

ReadingWidgetSnapshot _snapshot({
  required bool showBookDetails,
  ReadingWidgetDesign design = ReadingWidgetDesign.desk,
  ReadingWidgetSkin skin = ReadingWidgetSkin.seasons,
  ReadingWidgetCurrentBook? currentBook = const ReadingWidgetCurrentBook(
    title: _privateTitle,
    chapter: _privateChapter,
  ),
  ReadingWidgetCompletion? latestCompletion,
  int dailyGoalMinutes = 30,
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
        ReadingWidgetDay(
          date: DateTime(2026, 12, 2 + i),
          verifiedSeconds: i == 6 ? 900 : 600,
        ),
    ],
    currentBook: currentBook,
    latestCompletion:
        latestCompletion ??
        ReadingWidgetCompletion(
          completedAt: day,
          bookId: 99,
          title: _privateCompletionTitle,
          author: '隐名作者',
          coverPath: '/tmp/secret-cover.png',
        ),
    showBookDetails: showBookDetails,
    design: design,
    skin: skin,
    dailyGoalMinutes: dailyGoalMinutes,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReadingDesktopCard size x brightness x privacy matrix', () {
    testWidgets(
      'desk card renders small, medium, and large in light and dark modes without leaking hidden title',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          for (final size in ReadingDesktopSize.values) {
            for (final brightness in Brightness.values) {
              for (final showBookDetails in [false, true]) {
                final data = _snapshot(
                  showBookDetails: showBookDetails,
                  design: ReadingWidgetDesign.desk,
                );
                await tester.pumpWidget(
                  MaterialApp(
                    home: Scaffold(
                      body: Center(
                        child: ReadingDesktopCard(
                          data: data,
                          size: size,
                          brightness: brightness,
                        ),
                      ),
                    ),
                  ),
                );
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '${size.name}/${brightness.name}/$showBookDetails',
                );
                expect(
                  tester.getSize(find.byType(ReadingDesktopCard)),
                  Size(size.previewWidth, size.previewHeight),
                  reason: '${size.name}/${brightness.name}/$showBookDetails',
                );
                if (showBookDetails) {
                  expect(
                    find.bySemanticsLabel(RegExp('继续阅读 $_privateTitle')),
                    findsOneWidget,
                    reason: '${size.name}/${brightness.name}/shown',
                  );
                  expect(
                    find.bySemanticsLabel(RegExp('今日 15 分钟')),
                    findsOneWidget,
                    reason: '${size.name}/${brightness.name}/shown',
                  );
                } else {
                  expect(
                    find.bySemanticsLabel(RegExp('今日阅读 15 分钟')),
                    findsOneWidget,
                    reason: '${size.name}/${brightness.name}/hidden',
                  );
                  expect(
                    find.bySemanticsLabel(RegExp('连续 4 天')),
                    findsOneWidget,
                    reason: '${size.name}/${brightness.name}/hidden',
                  );
                  expect(
                    find.bySemanticsLabel(RegExp(_privateTitle)),
                    findsNothing,
                    reason: '${size.name}/${brightness.name}/hidden',
                  );
                }
              }
            }
          }
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'focus, memory, and quote cards respect privacy semantics across sizes and brightness',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          for (final size in ReadingDesktopSize.values) {
            for (final brightness in Brightness.values) {
              for (final showBookDetails in [false, true]) {
                // Focus
                await tester.pumpWidget(
                  MaterialApp(
                    home: Scaffold(
                      body: ReadingDesktopCard(
                        data: _snapshot(
                          showBookDetails: showBookDetails,
                          design: ReadingWidgetDesign.focus,
                        ),
                        size: size,
                        brightness: brightness,
                      ),
                    ),
                  ),
                );
                expect(tester.takeException(), isNull);
                expect(
                  find.bySemanticsLabel(RegExp('今日阅读 15 分钟')),
                  findsOneWidget,
                );
                expect(
                  find.bySemanticsLabel(RegExp(_privateTitle)),
                  findsNothing,
                );

                // Memory
                await tester.pumpWidget(
                  MaterialApp(
                    home: Scaffold(
                      body: ReadingDesktopCard(
                        data: _snapshot(
                          showBookDetails: showBookDetails,
                          design: ReadingWidgetDesign.memory,
                        ),
                        size: size,
                        brightness: brightness,
                      ),
                    ),
                  ),
                );
                expect(tester.takeException(), isNull);
                if (showBookDetails) {
                  expect(
                    find.bySemanticsLabel(_privateCompletionTitle),
                    findsOneWidget,
                  );
                } else {
                  expect(find.bySemanticsLabel('阅读纪念'), findsOneWidget);
                  expect(
                    find.bySemanticsLabel(RegExp(_privateCompletionTitle)),
                    findsNothing,
                  );
                }

                // Quote
                await tester.pumpWidget(
                  MaterialApp(
                    home: Scaffold(
                      body: ReadingDesktopCard(
                        data: _snapshot(
                          showBookDetails: showBookDetails,
                          design: ReadingWidgetDesign.quote,
                        ),
                        size: size,
                        brightness: brightness,
                        quoteText: _quoteText,
                        quoteSource: _privateQuoteSource,
                        quoteCount: 5,
                      ),
                    ),
                  ),
                );
                expect(tester.takeException(), isNull);
                expect(find.bySemanticsLabel(_quoteText), findsOneWidget);
                expect(find.bySemanticsLabel(RegExp('秘密摘录来源')), findsNothing);
              }
            }
          }
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'renderReadingDesktopCard exports valid 2x PNG for all sizes and brightnesses',
      (tester) async {
        for (final size in ReadingDesktopSize.values) {
          for (final brightness in Brightness.values) {
            for (final showBookDetails in [false, true]) {
              final bytes = await tester.runAsync(
                () => renderReadingDesktopCard(
                  _snapshot(
                    showBookDetails: showBookDetails,
                    design: ReadingWidgetDesign.desk,
                  ),
                  size,
                  brightness: brightness,
                ),
              );
              expect(bytes, isNotNull);
              expect(bytes!.length, greaterThan(8));
              // PNG signature: 89 50 4E 47 0D 0A 1A 0A
              expect(
                bytes.sublist(0, 8),
                equals(Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10])),
              );
              final codec = await tester.runAsync(
                () => ui.instantiateImageCodec(bytes),
              );
              final frame = await tester.runAsync(() => codec!.getNextFrame());
              expect(frame!.image.width, (size.previewWidth * 2).round());
              expect(frame.image.height, (size.previewHeight * 2).round());
              frame.image.dispose();
              codec!.dispose();
            }
          }
        }
      },
    );
  });

  group('ReadingWidgetCards legacy config loading', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ReadingWidgetBridge.channel, (call) async {
            if (call.method == 'cardsSupported') return false;
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ReadingWidgetBridge.channel, null);
    });

    test(
      'migrates legacy skin and book details when reading_widget_cards_v1 is absent',
      () async {
        SharedPreferences.setMockInitialValues({
          'reading_widgets_skin_v1': 'ink',
          'reading_widgets_book_details_v1': true,
        });
        final prefs = await SharedPreferences.getInstance();
        final state = LibraryState(prefs);
        final cards = ReadingWidgetCards.forState(state);
        addTearDown(cards.dispose);

        await cards.attach();

        expect(
          cards.cards.map((c) => c.design).toList(),
          ReadingWidgetCards.designs,
        );
        for (final card in cards.cards) {
          expect(card.id, card.design.name);
          expect(card.skin, ReadingWidgetSkin.ink);
          expect(card.showBookDetails, isTrue);
          expect(card.appearance, ReadingWidgetAppearance.system);
        }

        final persisted = prefs.getString(ReadingWidgetCards.preferenceKey);
        expect(persisted, isNotNull);
        final decoded = (jsonDecode(persisted!) as List)
            .cast<Map<String, Object?>>();
        expect(decoded.length, ReadingWidgetCards.designs.length);
        expect(decoded.every((entry) => entry['skin'] == 'ink'), isTrue);
        expect(
          decoded.every((entry) => entry['showBookDetails'] == true),
          isTrue,
        );
      },
    );

    test(
      'defaults original legacy skin to seasons and hidden book details',
      () async {
        SharedPreferences.setMockInitialValues({
          'reading_widgets_skin_v1': 'original',
        });
        final prefs = await SharedPreferences.getInstance();
        final state = LibraryState(prefs);
        final cards = ReadingWidgetCards.forState(state);
        addTearDown(cards.dispose);

        await cards.attach();

        for (final card in cards.cards) {
          expect(card.skin, ReadingWidgetSkin.seasons);
          expect(card.showBookDetails, isFalse);
        }
      },
    );

    test(
      'preserves existing reading_widget_cards_v1 without overwriting from legacy keys',
      () async {
        final existing = [
          const ReadingWidgetCardConfig(
            id: 'custom_desk_1',
            design: ReadingWidgetDesign.desk,
            name: '我的桌卡',
            skin: ReadingWidgetSkin.paper,
            appearance: ReadingWidgetAppearance.dark,
            showBookDetails: false,
          ).toJson(),
        ];
        SharedPreferences.setMockInitialValues({
          ReadingWidgetCards.preferenceKey: jsonEncode(existing),
          'reading_widgets_skin_v1': 'ink',
          'reading_widgets_book_details_v1': true,
        });
        final prefs = await SharedPreferences.getInstance();
        final state = LibraryState(prefs);
        final cards = ReadingWidgetCards.forState(state);
        addTearDown(cards.dispose);

        await cards.attach();

        expect(cards.cards, hasLength(1));
        final card = cards.cards.single;
        expect(card.id, 'custom_desk_1');
        expect(card.name, '我的桌卡');
        expect(card.design, ReadingWidgetDesign.desk);
        expect(card.skin, ReadingWidgetSkin.paper);
        expect(card.appearance, ReadingWidgetAppearance.dark);
        expect(card.showBookDetails, isFalse);
      },
    );

    test(
      'falls back to legacy keys when stored cards json is corrupted',
      () async {
        SharedPreferences.setMockInitialValues({
          ReadingWidgetCards.preferenceKey: '{not valid json',
          'reading_widgets_skin_v1': 'night',
          'reading_widgets_book_details_v1': false,
        });
        final prefs = await SharedPreferences.getInstance();
        final state = LibraryState(prefs);
        final cards = ReadingWidgetCards.forState(state);
        addTearDown(cards.dispose);

        await cards.attach();

        expect(cards.cards.length, ReadingWidgetCards.designs.length);
        for (final card in cards.cards) {
          expect(card.skin, ReadingWidgetSkin.night);
          expect(card.showBookDetails, isFalse);
        }
      },
    );
  });

  group('desk split-zone routing contract (Dart side)', () {
    test('covers all isLarge x showBookDetails x hasCurrentBook states', () {
      for (final isLarge in [false, true]) {
        for (final showBookDetails in [false, true]) {
          for (final hasCurrentBook in [false, true]) {
            final resumable = showBookDetails && hasCurrentBook;
            expect(
              ReadingWidgetDesign.desk.canContinue(
                showBookDetails: showBookDetails,
                hasCurrentBook: hasCurrentBook,
              ),
              resumable,
              reason:
                  'desk.canContinue($isLarge,$showBookDetails,$hasCurrentBook)',
            );
            expect(
              ReadingWidgetDesign.desk.showsResumeAction(
                isLarge: isLarge,
                showBookDetails: showBookDetails,
                hasCurrentBook: hasCurrentBook,
              ),
              resumable,
              reason:
                  'desk.showsResumeAction($isLarge,$showBookDetails,$hasCurrentBook)',
            );
            expect(
              ReadingWidgetDesign.desk.route(
                isLarge: isLarge,
                showBookDetails: showBookDetails,
                hasCurrentBook: hasCurrentBook,
              ),
              resumable ? 'continue' : 'statistics',
              reason: 'desk.route($isLarge,$showBookDetails,$hasCurrentBook)',
            );
            expect(
              ReadingWidgetDesign.focus.route(
                isLarge: isLarge,
                showBookDetails: showBookDetails,
                hasCurrentBook: hasCurrentBook,
              ),
              'statistics',
              reason: 'focus.route($isLarge,$showBookDetails,$hasCurrentBook)',
            );
            expect(
              ReadingWidgetDesign.focus.showsResumeAction(
                isLarge: isLarge,
                showBookDetails: showBookDetails,
                hasCurrentBook: hasCurrentBook,
              ),
              isLarge && resumable,
              reason:
                  'focus.showsResumeAction($isLarge,$showBookDetails,$hasCurrentBook)',
            );
          }
        }
      }
    });
  });
}
