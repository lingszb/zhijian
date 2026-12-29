import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/reading_widget_controller.dart';

class _FakeReadingWidgetChannel {
  String? coldStartDestination;
  bool throwMissingPlugin = false;
  int consumeCalls = 0;

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ReadingWidgetBridge.channel, _handle);
  }

  void uninstall() {
    ReadingWidgetBridge.stop();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ReadingWidgetBridge.channel, null);
  }

  Future<Object?> _handle(MethodCall call) async {
    if (call.method == 'consumeOpenRequest') {
      consumeCalls++;
      if (throwMissingPlugin) {
        throw MissingPluginException('No implementation found');
      }
      final next = coldStartDestination;
      coldStartDestination = null;
      return next;
    }
    return null;
  }

  Future<void> emitFromHost(String method, [Object? arguments]) async {
    const codec = StandardMethodCodec();
    final message = codec.encodeMethodCall(MethodCall(method, arguments));
    final completer = Completer<void>();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(ReadingWidgetBridge.channel.name, message, (_) {
          completer.complete();
        });
    await completer.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeReadingWidgetChannel fakeChannel;

  final validDestinations = <String>[
    'statistics',
    'moments',
    'continue',
    'excerpts',
    'configure:0',
    'configure:42',
    'configure:${'9' * 32}',
  ];

  final invalidDestinations = <String>[
    '',
    'unknown',
    'statistics ',
    ' statistics',
    'STATISTICS',
    'moments/extra',
    'continue?id=1',
    'excerpts\n',
    'configure:',
    'configure:abc',
    'configure:-1',
    'configure:12a',
    'configure:12\n',
    'configure:${'1' * 33}',
  ];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    fakeChannel = _FakeReadingWidgetChannel()..install();
  });

  tearDown(() {
    fakeChannel.uninstall();
    debugDefaultTargetPlatformOverride = null;
  });

  group('ReadingWidgetBridge.start cold start consumeOpenRequest', () {
    test('forwards every valid cold-start destination', () async {
      for (final target in validDestinations) {
        final opened = <String>[];
        fakeChannel.coldStartDestination = target;
        await ReadingWidgetBridge.start(opened.add);
        expect(opened, [target], reason: 'Expected valid target: $target');
      }
      expect(fakeChannel.consumeCalls, validDestinations.length);
    });

    test('does nothing when consumeOpenRequest returns null', () async {
      final opened = <String>[];
      fakeChannel.coldStartDestination = null;
      await ReadingWidgetBridge.start(opened.add);
      expect(fakeChannel.consumeCalls, 1);
      expect(opened, isEmpty);
    });

    test('rejects illegal cold-start destinations', () async {
      for (final target in invalidDestinations) {
        final opened = <String>[];
        fakeChannel.coldStartDestination = target;
        await ReadingWidgetBridge.start(opened.add);
        expect(opened, isEmpty, reason: 'Expected rejection for: "$target"');
      }
      expect(fakeChannel.consumeCalls, invalidDestinations.length);
    });

    test('swallows MissingPluginException on consumeOpenRequest', () async {
      final opened = <String>[];
      fakeChannel.throwMissingPlugin = true;
      await ReadingWidgetBridge.start(opened.add);
      expect(fakeChannel.consumeCalls, 1);
      expect(opened, isEmpty);
    });

    test('returns early on non-Android platforms', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final opened = <String>[];
      fakeChannel.coldStartDestination = 'statistics';
      await ReadingWidgetBridge.start(opened.add);
      expect(fakeChannel.consumeCalls, 0);
      expect(opened, isEmpty);

      await fakeChannel.emitFromHost('openReadingSurface', 'statistics');
      expect(opened, isEmpty);
    });
  });

  group('ReadingWidgetBridge openReadingSurface handler', () {
    test(
      'forwards only legal destinations and ignores other methods',
      () async {
        final opened = <String>[];
        await ReadingWidgetBridge.start(opened.add);

        for (final target in validDestinations) {
          await fakeChannel.emitFromHost('openReadingSurface', target);
        }
        for (final target in invalidDestinations) {
          await fakeChannel.emitFromHost('openReadingSurface', target);
        }
        await fakeChannel.emitFromHost('openReadingSurface', null);
        await fakeChannel.emitFromHost('openReadingSurface', 12);
        await fakeChannel.emitFromHost('openReadingSurface', {
          'destination': 'statistics',
        });
        await fakeChannel.emitFromHost('unexpectedMethod', 'statistics');

        expect(opened, validDestinations);
      },
    );

    test('stop clears the method call handler', () async {
      final opened = <String>[];
      await ReadingWidgetBridge.start(opened.add);

      await fakeChannel.emitFromHost('openReadingSurface', 'moments');
      expect(opened, ['moments']);

      ReadingWidgetBridge.stop();
      await fakeChannel.emitFromHost('openReadingSurface', 'statistics');
      expect(opened, ['moments']);
    });
  });
}
