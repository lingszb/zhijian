import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/dictionary_sheet.dart';
import 'package:wenku8_flutter/dictionary_store.dart';

class _TestStore extends DictionaryStore {
  _TestStore(Directory directory) : super(directory: directory);

  /// Once preloaded in a real async zone, keep widget builds from awaiting the
  /// root-zone load future inside the fake async test zone.
  bool preloaded = false;

  @override
  Future<void> load() => preloaded ? Future<void>.value() : super.load();
}

DictionaryStore _writeStore(Directory root, List<String> names) {
  final dictionaries = [
    for (final (index, name) in names.indexed)
      UserDictionary(
        id: 'dict-$index',
        name: name,
        source: DictionaryAsset(
          file: 'dict$index.mdx',
          sourceName: '$name.mdx',
          entries: 1,
          bytes: 16,
        ),
        storedBytes: 16,
      ),
  ];
  File('${root.path}/dictionaries.json').writeAsStringSync(
    jsonEncode({
      'schema': 1,
      'dictionaries': dictionaries.map((item) => item.toJson()).toList(),
    }),
  );
  return _TestStore(root);
}

Directory _tempRoot(String prefix) {
  final base = Directory('.tmp/verification')..createSync(recursive: true);
  final root = base.createTempSync(prefix);
  addTearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  return root;
}

void main() {
  test('reorder inserts at the post-removal target index', () async {
    final root = _tempRoot('dict-reorder-');
    final store = _writeStore(root, ['甲词典', '乙词典', '丙词典']);
    addTearDown(store.dispose);
    await store.load();
    expect(store.dictionaries.map((item) => item.name), ['甲词典', '乙词典', '丙词典']);

    // Dragging the first item below the last reports target 2 (not 3).
    await store.reorder(0, 2);
    expect(store.dictionaries.map((item) => item.name), ['乙词典', '丙词典', '甲词典']);

    // Moving upward keeps the direct insert index.
    await store.reorder(2, 0);
    expect(store.dictionaries.map((item) => item.name), ['甲词典', '乙词典', '丙词典']);

    await store.reorder(0, 1);
    expect(store.dictionaries.map((item) => item.name), ['乙词典', '甲词典', '丙词典']);

    // Out-of-range targets never change the stored order.
    await store.reorder(0, 3);
    await store.reorder(-1, 0);
    await store.reorder(3, 0);
    expect(store.dictionaries.map((item) => item.name), ['乙词典', '甲词典', '丙词典']);

    final reloaded = DictionaryStore(directory: root);
    addTearDown(reloaded.dispose);
    await reloaded.load();
    expect(reloaded.dictionaries.map((item) => item.name), [
      '乙词典',
      '甲词典',
      '丙词典',
    ]);
  });

  testWidgets('management sheet forwards onReorderItem targets to the store', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = _tempRoot('dict-sheet-');
    final store = _writeStore(root, ['甲词典', '乙词典', '丙词典']) as _TestStore;
    addTearDown(store.dispose);
    await tester.runAsync(store.load);
    store.preloaded = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DictionaryManagementSheet(store: store)),
      ),
    );
    await tester.pump();
    expect(find.text('甲词典'), findsOneWidget);

    final list = tester.widget<ReorderableListView>(
      find.byKey(const ValueKey('dictionary-priority-list')),
    );
    final reorder = list.onReorderItem;
    expect(reorder, isNotNull);
    // The list reports the post-removal target index for a downward drag.
    await tester.runAsync(() async {
      reorder!(0, 2);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    // The write is fire-and-forget real file IO; interleave pumps with time.
    for (var i = 0; i < 100 && store.dictionaries.last.id != 'dict-0'; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pump();
    expect(store.dictionaries.map((item) => item.id), [
      'dict-1',
      'dict-2',
      'dict-0',
    ]);
    await tester.pumpAndSettle();
    double top(String id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
    expect(top('dict-1'), lessThan(top('dict-2')));
    expect(top('dict-2'), lessThan(top('dict-0')));
    expect(tester.takeException(), isNull);
  });
}
