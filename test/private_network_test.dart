import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/cloud_sources.dart';
import 'package:wenku8_flutter/listening/custom_tts.dart';
import 'package:wenku8_flutter/listening/models.dart';
import 'package:wenku8_flutter/private_network.dart';

class _MemoryCloudStorage implements CloudConfigStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

class _MemorySpeechStorage implements CustomSpeechStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? next) async => value = next;
}

class _NeverConnectHttpClient extends Fake implements HttpClient {
  @override
  Duration? connectionTimeout;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      throw StateError('Must not connect to $url');
  @override
  Future<HttpClientRequest> postUrl(Uri url) =>
      throw StateError('Must not connect to $url');
  @override
  void close({bool force = false}) {}
}

String _ipv4(int a, int b, int c, int d) => [a, b, c, d].join('.');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('org.mewx.wenku8/network_status');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('host classification', () {
    test('detects private IPv4, IPv6, localhost, and .local hosts', () {
      for (final host in [
        '127.0.0.1',
        '127.255.255.254',
        _ipv4(10, 0, 0, 1),
        _ipv4(10, 255, 255, 255),
        '172.16.0.1',
        '172.31.255.254',
        _ipv4(192, 168, 0, 1),
        _ipv4(192, 168, 1, 100),
        '169.254.1.1',
        '0.0.0.0',
        '::1',
        '[::1]',
        '::',
        'fc00::1',
        'fd12:3456:789a::1',
        '[fd12:3456::1]',
        'fe80::1',
        '[fe80::1%wlan0]',
        '[fe80::1%25wlan0]',
        '::ffff:${_ipv4(192, 168, 1, 1)}',
        '::ffff:127.0.0.1',
        'localhost',
        'LOCALHOST',
        'localhost.',
        'app.localhost',
        'nas.local',
        'NAS.LOCAL.',
        'printer.local',
      ]) {
        expect(
          classifyHost(host),
          HostNetworkKind.private,
          reason: 'Expected $host to be private',
        );
        expect(isPrivateNetworkHost(host), isTrue);
      }
    });

    test('keeps public domains and public IPs classified as public', () {
      for (final host in [
        'speech.platform.bing.com',
        'github.com',
        'drive.quark.cn',
        'pan.quark.cn',
        's3.us-east-1.amazonaws.com',
        'example.com',
        '8.8.8.8',
        '1.1.1.1',
        '172.15.255.255',
        '172.32.0.1',
        '192.167.1.1',
        '169.253.0.1',
        '2001:4860:4860::8888',
        '::ffff:8.8.8.8',
      ]) {
        expect(
          classifyHost(host),
          HostNetworkKind.public,
          reason: 'Expected $host to be public',
        );
        expect(isPrivateNetworkHost(host), isFalse);
      }
    });

    test('never treats unparseable or invalid hosts as public', () {
      for (final host in [
        '',
        '   ',
        '[::1',
        '::1]',
        '[[::1]]',
        '999.1.1.1',
        [192, 168, 1].join('.'),
        ['192', '168', '01', '1'].join('.'),
        '0x7f.0.0.1',
        '0x7f000001',
        'bad host',
        'foo..bar',
        '.local',
        'a/b',
        'user@example.com',
        'fe80::not-an-ip',
      ]) {
        expect(
          classifyHost(host),
          HostNetworkKind.invalid,
          reason: 'Expected $host to be invalid',
        );
        expect(isPrivateNetworkHost(host), isFalse);
      }
    });
  });

  group('platform permission channel', () {
    test('returns unavailable when plugin is missing or non-Android', () async {
      const permission = LocalNetworkPermission();
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw MissingPluginException();
      });
      expect(await permission.check(), LocalNetworkAccess.unavailable);
      expect(await permission.request(), LocalNetworkAccess.unavailable);

      await expectLater(
        permission.ensureAccessForUri(
          Uri.parse('http://${_ipv4(192, 168, 1, 5)}/dav/'),
        ),
        throwsA(isA<LocalNetworkAccessException>()),
      );

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(await permission.check(), LocalNetworkAccess.unavailable);
      expect(await permission.request(), LocalNetworkAccess.unavailable);
    });

    test('public URIs never invoke local-network permission methods', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return 'denied';
      });
      const permission = LocalNetworkPermission();
      for (final url in [
        'https://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1',
        'https://github.com/lingszb/zhijian',
        'https://drive.quark.cn/1/clouddrive',
        'https://s3.us-east-1.amazonaws.com/bucket',
      ]) {
        await permission.ensureAccessForUri(Uri.parse(url));
      }
      expect(calls, isEmpty);
    });

    test(
      'invalid host URI is rejected without claiming public access',
      () async {
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return 'granted';
        });
        const permission = LocalNetworkPermission();
        await expectLater(
          permission.ensureAccessForUri(
            Uri.parse('https://example.com').replace(host: ''),
          ),
          throwsA(
            isA<LocalNetworkAccessException>().having(
              (e) => e.invalidHost,
              'invalidHost',
              isTrue,
            ),
          ),
        );
        expect(calls, isEmpty);
      },
    );

    test(
      'denial throws distinct error and subsequent attempt requests again',
      () async {
        final calls = <String>[];
        var status = 'denied';
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'checkLocalNetwork') return status;
          if (call.method == 'requestLocalNetwork') return status;
          return null;
        });
        const permission = LocalNetworkPermission();
        final uri = Uri.parse('http://nas.local:5244/dav/');

        await expectLater(
          permission.ensureAccessForUri(uri),
          throwsA(
            isA<LocalNetworkAccessException>().having(
              (e) => e.message,
              'message',
              contains('未授权本地网络权限'),
            ),
          ),
        );
        expect(calls, ['checkLocalNetwork', 'requestLocalNetwork']);

        calls.clear();
        status = 'granted';
        await permission.ensureAccessForUri(uri);
        expect(calls, ['checkLocalNetwork']);

        calls.clear();
        status = 'denied';
        await expectLater(
          permission.ensureAccessForUri(uri),
          throwsA(isA<LocalNetworkAccessException>()),
        );
        expect(calls, ['checkLocalNetwork', 'requestLocalNetwork']);
      },
    );
  });

  group('cloud and custom speech integration', () {
    test(
      'legacy CloudSourceConfig and CustomSpeechConfig round-trip cleanly',
      () {
        final cloudRecord = {
          'kind': 'webdav',
          'address': 'http://${_ipv4(192, 168, 1, 20)}:5244/dav/',
          'username': 'reader',
          'password': 'secret',
          'cookie': '',
          'allowHttp': true,
        };
        final cloud = CloudSourceConfig.fromRecord(cloudRecord);
        expect(cloud.toRecord(), cloudRecord);
        expect(isPrivateNetworkUri(cloud.endpoint), isTrue);

        final speech = CustomSpeechConfig.create(
          voiceId: 'zh-CN-XiaoxiaoNeural',
          locale: 'zh-CN',
          endpoint: 'https://nas.local/v1/audio/speech',
          protocol: CustomSpeechProtocol.openAiSpeech,
          authentication: CustomSpeechAuthentication.bearer,
          apiKey: 'secret-token',
          model: 'tts-1',
        );
        final restoredSpeech = CustomSpeechConfig.fromJson(
          jsonDecode(jsonEncode(speech.toJson())),
        );
        expect(restoredSpeech.endpoint, speech.endpoint);
        expect(restoredSpeech.namespace, speech.namespace);
      },
    );

    test(
      'WebDAV denial retains saved config and uses distinct error text',
      () async {
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return 'denied';
        });
        final storage = _MemoryCloudStorage();
        final settings = CloudSourceSettings(storage: storage);
        final config = CloudSourceConfig(
          kind: CloudSourceKind.webdav,
          address: 'http://${_ipv4(192, 168, 1, 20)}:5244/dav/',
          username: 'reader',
          password: 'secret',
          allowHttp: true,
        );
        await settings.save(CloudSourceKind.webdav, config);

        final client = WebDavBookClient(
          config,
          http: CloudHttp(clientFactory: _NeverConnectHttpClient.new),
        );
        try {
          await client.list(client.root);
          fail('Expected local-network permission denial');
        } catch (error) {
          final message = cloudFailureMessage(error);
          expect(message, contains('未授权本地网络权限'));
          expect(
            message,
            isNot(cloudFailureMessage(const SocketException('failed'))),
          );
        }
        expect(calls, ['checkLocalNetwork', 'requestLocalNetwork']);
        expect(settings[CloudSourceKind.webdav]?.address, config.address);
        expect(storage.value, isNotNull);
        settings.dispose();
      },
    );

    test(
      'CustomSpeech denial retains saved config and uses distinct error text',
      () async {
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return 'denied';
        });
        final storage = _MemorySpeechStorage();
        final settings = CustomSpeechSettings(storage: storage);
        final config = CustomSpeechConfig.create(
          voiceId: 'alloy',
          locale: 'zh-CN',
          endpoint: 'https://nas.local/v1/audio/speech',
          protocol: CustomSpeechProtocol.openAiSpeech,
          authentication: CustomSpeechAuthentication.bearer,
          apiKey: 'secret-token',
          model: 'tts-1',
        );
        await settings.save(config);

        await expectLater(
          CustomSpeechClient(
            clientFactory: _NeverConnectHttpClient.new,
          ).synthesize('测试文本', config, SpeechCancellation()),
          throwsA(
            isA<SpeechFailure>().having(
              (e) => e.message,
              'message',
              contains('未授权本地网络权限'),
            ),
          ),
        );
        expect(calls, ['checkLocalNetwork', 'requestLocalNetwork']);
        expect(settings.config?.endpoint, config.endpoint);
        expect(storage.value, isNotNull);
        settings.dispose();
      },
    );
  });
}
