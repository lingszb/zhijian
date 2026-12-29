import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenku8_flutter/book_documents.dart';
import 'package:wenku8_flutter/book_open_monitor.dart';
import 'package:wenku8_flutter/catalog.dart';
import 'package:wenku8_flutter/library_state.dart';
import 'package:wenku8_flutter/local_books.dart';
import 'package:wenku8_flutter/local_import_options.dart';

class _FakeLocalBookStore extends LocalBookStore {
  _FakeLocalBookStore()
    : super(Directory('.tmp/verification/unused-book-open-store'));

  final imported = <({String name, String path})>[];
  final stored = <int, Novel>{};
  bool exposeBookAfterImport = true;

  @override
  Future<Novel> importFile(
    String name,
    String path, {
    String? text,
    String? decodedPath,
    LocalImportOptions options = const LocalImportOptions(),
    bool recoverDamagedEpub = false,
  }) async {
    imported.add((name: name, path: path));
    final novel = Novel(
      id: localBookIdStart + imported.length,
      title: name,
      author: '',
      genre: '',
      summary: '',
      colors: const [],
    );
    if (exposeBookAfterImport) {
      stored[novel.id] = novel;
    }
    return novel;
  }

  @override
  Novel? book(int id) => stored[id];
}

class _FakeBookOpenChannel {
  final pendingQueue = <Map<String, dynamic>?>[];
  final methodCalls = <MethodCall>[];
  final resolvedArgs = <Map<dynamic, dynamic>>[];
  final finishedIds = <String>[];
  int pendingCalls = 0;
  bool throwMissingPluginOnPending = false;
  Map<String, dynamic> Function(String id, bool copy)? onResolve;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(BookDocuments.channel, _handle);
  }

  void uninstall() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(BookDocuments.channel, null);
  }

  Future<Object?> _handle(MethodCall call) async {
    methodCalls.add(call);
    switch (call.method) {
      case 'pendingBookOpen':
        pendingCalls++;
        if (throwMissingPluginOnPending) {
          throw MissingPluginException('No implementation found');
        }
        return pendingQueue.isEmpty ? null : pendingQueue.removeAt(0);
      case 'resolveBookOpen':
        final args = Map<dynamic, dynamic>.from(
          call.arguments as Map<dynamic, dynamic>,
        );
        resolvedArgs.add(args);
        final id = args['id'] as String;
        final copy = args['copy'] == true;
        return onResolve?.call(id, copy) ??
            <String, dynamic>{'name': 'sample.epub', 'path': '/fake/$id.epub'};
      case 'finishBookOpen':
        final args = call.arguments as Map<dynamic, dynamic>;
        finishedIds.add(args['id'] as String);
        return null;
      case 'releaseBooks':
        return null;
      default:
        return null;
    }
  }

  Future<void> emitFromHost(String method, [Object? arguments]) async {
    const codec = StandardMethodCodec();
    final message = codec.encodeMethodCall(MethodCall(method, arguments));
    final completer = Completer<void>();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(BookDocuments.channel.name, message, (_) {
          completer.complete();
        });
    await completer.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeBookOpenChannel fakeChannel;

  setUp(() {
    fakeChannel = _FakeBookOpenChannel()..install();
  });

  tearDown(() {
    fakeChannel.uninstall();
  });

  group('BookDocuments.pendingOpen', () {
    test('returns null when inbox is empty', () async {
      final documents = BookDocuments();
      final result = await documents.pendingOpen();
      expect(result, isNull);
      expect(fakeChannel.pendingCalls, 1);
    });

    test('parses valid minimal and full requests', () async {
      final documents = BookDocuments();
      fakeChannel.pendingQueue.addAll([
        {'id': 'req-1', 'name': 'minimal.epub'},
        {
          'id': 'req-2',
          'name': 'full.txt',
          'canLink': true,
          'sourceName': 'Files',
          'sourceLocation': 'Downloads',
          'canLocate': true,
          'canMove': true,
          'error': '读取失败',
        },
        {
          'id': 'req-3',
          'name': 'coerce.epub',
          'canLink': 'true',
          'canLocate': 1,
          'canMove': null,
        },
      ]);

      final minimal = await documents.pendingOpen();
      expect(minimal, isNotNull);
      expect(minimal!.id, 'req-1');
      expect(minimal.name, 'minimal.epub');
      expect(minimal.canLink, isFalse);
      expect(minimal.canLocate, isFalse);
      expect(minimal.canMove, isFalse);
      expect(minimal.sourceName, isNull);
      expect(minimal.sourceLocation, isNull);
      expect(minimal.error, isNull);

      final full = await documents.pendingOpen();
      expect(full, isNotNull);
      expect(full!.id, 'req-2');
      expect(full.name, 'full.txt');
      expect(full.canLink, isTrue);
      expect(full.sourceName, 'Files');
      expect(full.sourceLocation, 'Downloads');
      expect(full.canLocate, isTrue);
      expect(full.canMove, isTrue);
      expect(full.error, '读取失败');

      final coerced = await documents.pendingOpen();
      expect(coerced, isNotNull);
      expect(coerced!.canLink, isFalse);
      expect(coerced.canLocate, isFalse);
      expect(coerced.canMove, isFalse);
    });

    test(
      'throws FormatException for invalid or missing typed fields',
      () async {
        final documents = BookDocuments();
        final badPayloads = <Map<String, dynamic>>[
          {'name': 'missing-id.epub'},
          {'id': 42, 'name': 'int-id.epub'},
          {'id': 'missing-name'},
          {'id': 'int-name', 'name': 123},
          {'id': 'bad-source', 'name': 'a.epub', 'sourceName': 99},
          {'id': 'bad-location', 'name': 'a.epub', 'sourceLocation': false},
          {'id': 'bad-error', 'name': 'a.epub', 'error': 404},
        ];

        for (final payload in badPayloads) {
          fakeChannel.pendingQueue.add(payload);
          await expectLater(
            documents.pendingOpen(),
            throwsA(isA<BookOpenRequestException>()),
            reason: 'Expected BookOpenRequestException for payload: $payload',
          );
        }
        expect(fakeChannel.finishedIds, [
          'missing-name',
          'int-name',
          'bad-source',
          'bad-location',
          'bad-error',
        ]);
      },
    );
  });

  group('BookOpenMonitor', () {
    Future<({LibraryState library, _FakeLocalBookStore books})>
    createState() async {
      SharedPreferences.setMockInitialValues({'linkLocalBooks.v1': false});
      final library = LibraryState(await SharedPreferences.getInstance());
      final books = _FakeLocalBookStore();
      return (library: library, books: books);
    }

    Future<void> flushAsync(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets(
      'consumes pending request after first frame and opens imported novel',
      (tester) async {
        final state = await createState();
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);

        fakeChannel.pendingQueue.add({
          'id': 'open-1',
          'name': 'story.epub',
          'canLink': false,
        });
        fakeChannel.onResolve = (id, copy) => {
          'name': 'story.epub',
          'path': '/fake/$id.epub',
        };

        final opened = <Novel>[];
        final settled = <bool>[];
        var requested = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (novel) async => opened.add(novel),
                onOpenRequested: () => requested++,
                onInitialInboxSettled: settled.add,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 2);
        expect(requested, 1);
        expect(fakeChannel.resolvedArgs, [
          {'id': 'open-1', 'copy': true},
        ]);
        expect(state.books.imported, [
          (name: 'story.epub', path: '/fake/open-1.epub'),
        ]);
        expect(opened.map((n) => n.title), ['story.epub']);
        expect(fakeChannel.finishedIds, ['open-1']);
        expect(settled, [true]);
      },
    );

    testWidgets('reports false when initial inbox is empty', (tester) async {
      final state = await createState();
      addTearDown(state.library.dispose);
      addTearDown(state.books.dispose);

      final opened = <Novel>[];
      final settled = <bool>[];
      var requested = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookOpenMonitor(
              books: state.books,
              library: state.library,
              onOpen: (novel) async => opened.add(novel),
              onOpenRequested: () => requested++,
              onInitialInboxSettled: settled.add,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await flushAsync(tester);

      expect(fakeChannel.pendingCalls, 1);
      expect(requested, 0);
      expect(fakeChannel.resolvedArgs, isEmpty);
      expect(fakeChannel.finishedIds, isEmpty);
      expect(opened, isEmpty);
      expect(settled, [false]);
    });

    testWidgets(
      'does not call onOpen when store does not expose imported book',
      (tester) async {
        final state = await createState();
        state.books.exposeBookAfterImport = false;
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);

        fakeChannel.pendingQueue.add({
          'id': 'open-missing',
          'name': 'ghost.epub',
          'canLink': false,
        });

        final opened = <Novel>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (novel) async => opened.add(novel),
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);

        expect(state.books.imported, hasLength(1));
        expect(opened, isEmpty);
        expect(fakeChannel.finishedIds, ['open-missing']);
      },
    );

    testWidgets('finishes errored request without resolving or opening', (
      tester,
    ) async {
      final state = await createState();
      addTearDown(state.library.dispose);
      addTearDown(state.books.dispose);

      fakeChannel.pendingQueue.add({
        'id': 'open-err',
        'name': 'broken.epub',
        'error': '文件已失效',
      });

      final opened = <Novel>[];
      final settled = <bool>[];
      var requested = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookOpenMonitor(
              books: state.books,
              library: state.library,
              onOpen: (novel) async => opened.add(novel),
              onOpenRequested: () => requested++,
              onInitialInboxSettled: settled.add,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await flushAsync(tester);

      expect(requested, 1);
      expect(fakeChannel.resolvedArgs, isEmpty);
      expect(state.books.imported, isEmpty);
      expect(opened, isEmpty);
      expect(fakeChannel.finishedIds, ['open-err']);
      expect(settled, [true]);
    });

    testWidgets(
      'does not consume while paused and drains after returning to resumed',
      (tester) async {
        final state = await createState();
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);
        addTearDown(
          () => tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          ),
        );

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        fakeChannel.pendingQueue.add({
          'id': 'open-bg',
          'name': 'later.epub',
          'canLink': false,
        });

        final opened = <Novel>[];
        final settled = <bool>[];
        var requested = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (novel) async => opened.add(novel),
                onOpenRequested: () => requested++,
                onInitialInboxSettled: settled.add,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);
        await fakeChannel.emitFromHost('bookOpenAvailable');
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 0);
        expect(requested, 0);
        expect(fakeChannel.resolvedArgs, isEmpty);
        expect(fakeChannel.finishedIds, isEmpty);
        expect(settled, isEmpty);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 2);
        expect(requested, 1);
        expect(fakeChannel.resolvedArgs, [
          {'id': 'open-bg', 'copy': true},
        ]);
        expect(opened, hasLength(1));
        expect(fakeChannel.finishedIds, ['open-bg']);
        expect(settled, [true]);
      },
    );

    testWidgets(
      'bookOpenAvailable triggers another drain without re-settling',
      (tester) async {
        final state = await createState();
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);

        final opened = <Novel>[];
        final settled = <bool>[];
        var requested = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (novel) async => opened.add(novel),
                onOpenRequested: () => requested++,
                onInitialInboxSettled: settled.add,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 1);
        expect(settled, [false]);

        await fakeChannel.emitFromHost('unrelatedMethod');
        await flushAsync(tester);
        expect(fakeChannel.pendingCalls, 1);

        fakeChannel.pendingQueue.add({
          'id': 'open-warm',
          'name': 'warm.epub',
          'canLink': false,
        });
        fakeChannel.onResolve = (id, copy) => {
          'name': 'warm.epub',
          'path': '/fake/$id.epub',
        };
        await fakeChannel.emitFromHost('bookOpenAvailable');
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 3);
        expect(requested, 1);
        expect(fakeChannel.resolvedArgs, [
          {'id': 'open-warm', 'copy': true},
        ]);
        expect(opened.map((n) => n.title), ['warm.epub']);
        expect(fakeChannel.finishedIds, ['open-warm']);
        expect(settled, [false]);
      },
    );

    testWidgets(
      'swallows MissingPluginException and settles initial inbox as false',
      (tester) async {
        final state = await createState();
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);
        fakeChannel.throwMissingPluginOnPending = true;

        final settled = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (_) async {},
                onInitialInboxSettled: settled.add,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 1);
        expect(settled, [false]);
      },
    );

    testWidgets('malformed pending request is finished and does not crash', (
      tester,
    ) async {
      final state = await createState();
      addTearDown(state.library.dispose);
      addTearDown(state.books.dispose);

      fakeChannel.pendingQueue.addAll([
        {'id': 'bad-open', 'name': 12},
        {'id': 'open-after-bad', 'name': 'story.epub', 'canLink': false},
      ]);
      fakeChannel.onResolve = (id, copy) => {
        'name': 'story.epub',
        'path': '/fake/$id.epub',
      };

      final opened = <Novel>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookOpenMonitor(
              books: state.books,
              library: state.library,
              onOpen: (novel) async => opened.add(novel),
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await flushAsync(tester);

      expect(fakeChannel.finishedIds, contains('bad-open'));
      expect(opened.map((novel) => novel.title), ['story.epub']);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'pending request without id stops draining instead of spinning',
      (tester) async {
        final state = await createState();
        addTearDown(state.library.dispose);
        addTearDown(state.books.dispose);

        fakeChannel.pendingQueue.addAll([
          {'name': 'missing-id.epub'},
          {
            'id': 'open-after-missing-id',
            'name': 'story.epub',
            'canLink': false,
          },
        ]);

        final opened = <Novel>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BookOpenMonitor(
                books: state.books,
                library: state.library,
                onOpen: (novel) async => opened.add(novel),
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await flushAsync(tester);

        expect(fakeChannel.pendingCalls, 1);
        expect(fakeChannel.finishedIds, isEmpty);
        expect(opened, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('clears channel handler on dispose', (tester) async {
      final state = await createState();
      addTearDown(state.library.dispose);
      addTearDown(state.books.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookOpenMonitor(
              books: state.books,
              library: state.library,
              onOpen: (_) async {},
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
      await flushAsync(tester);
      expect(fakeChannel.pendingCalls, 1);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await flushAsync(tester);

      fakeChannel.pendingQueue.add({
        'id': 'after-dispose',
        'name': 'ignored.epub',
      });
      await fakeChannel.emitFromHost('bookOpenAvailable');
      await flushAsync(tester);

      expect(fakeChannel.pendingCalls, 1);
      expect(fakeChannel.finishedIds, isEmpty);
    });
  });
}
