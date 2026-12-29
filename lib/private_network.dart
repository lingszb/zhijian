import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum HostNetworkKind { public, private, invalid }

enum LocalNetworkAccess { granted, denied, notRequired, unavailable }

final _ipv4Shape = RegExp(r'^[0-9.]+$');
final _hexOrOctalIpShape = RegExp(
  r'^0x[0-9a-f]+(?:\.(?:0x[0-9a-f]+|[0-9]+))*$',
);
final _forbiddenHostChars = RegExp(r'[\s\x00-\x1f\x7f/\\?#@]');

bool _isPrivateIpv4(int a, int b, int c, int d) =>
    a == 127 ||
    a == 10 ||
    (a == 172 && b >= 16 && b <= 31) ||
    (a == 192 && b == 168) ||
    (a == 169 && b == 254) ||
    (a == 0 && b == 0 && c == 0 && d == 0);

bool _isPrivateIpv6(InternetAddress address) {
  final bytes = address.rawAddress;
  if (bytes.length != 16) return false;
  // ::1 (loopback) or :: (unspecified)
  var leadingZeros = true;
  for (var i = 0; i < 15; i++) {
    if (bytes[i] != 0) {
      leadingZeros = false;
      break;
    }
  }
  if (leadingZeros && (bytes[15] == 0 || bytes[15] == 1)) return true;
  // fc00::/7 (ULA)
  if ((bytes[0] & 0xfe) == 0xfc) return true;
  // fe80::/10 (link-local)
  if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
  // ::ffff:0:0/96 (IPv4-mapped IPv6)
  var v4Mapped = true;
  for (var i = 0; i < 10; i++) {
    if (bytes[i] != 0) {
      v4Mapped = false;
      break;
    }
  }
  if (v4Mapped && bytes[10] == 0xff && bytes[11] == 0xff) {
    return _isPrivateIpv4(bytes[12], bytes[13], bytes[14], bytes[15]);
  }
  return false;
}

HostNetworkKind _classifyIpv6(String value) {
  final zoneIndex = value.indexOf('%');
  final literal = zoneIndex >= 0 ? value.substring(0, zoneIndex) : value;
  if (literal.isEmpty) return HostNetworkKind.invalid;
  final parsed = InternetAddress.tryParse(literal);
  if (parsed == null || parsed.type != InternetAddressType.IPv6) {
    return HostNetworkKind.invalid;
  }
  return _isPrivateIpv6(parsed)
      ? HostNetworkKind.private
      : HostNetworkKind.public;
}

/// Classifies a host string as public, private/local-network, or invalid.
/// Unparseable hosts never return [HostNetworkKind.public].
HostNetworkKind classifyHost(String host) {
  if (host.isEmpty || _forbiddenHostChars.hasMatch(host)) {
    return HostNetworkKind.invalid;
  }
  if (host.startsWith('[') || host.endsWith(']')) {
    if (!host.startsWith('[') || !host.endsWith(']') || host.length <= 2) {
      return HostNetworkKind.invalid;
    }
    final inner = host.substring(1, host.length - 1);
    if (inner.contains('[') || inner.contains(']')) {
      return HostNetworkKind.invalid;
    }
    return _classifyIpv6(inner);
  }
  if (host.contains(':')) {
    return _classifyIpv6(host);
  }
  var normalized = host.toLowerCase();
  if (normalized.endsWith('.')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  if (normalized.isEmpty ||
      normalized.startsWith('.') ||
      normalized.endsWith('.') ||
      normalized.contains('..') ||
      normalized.length > 253) {
    return HostNetworkKind.invalid;
  }
  if (normalized == 'localhost' ||
      normalized.endsWith('.localhost') ||
      normalized.endsWith('.local')) {
    return HostNetworkKind.private;
  }
  if (_hexOrOctalIpShape.hasMatch(normalized)) {
    return HostNetworkKind.invalid;
  }
  if (_ipv4Shape.hasMatch(normalized)) {
    final parts = normalized.split('.');
    if (parts.length != 4) return HostNetworkKind.invalid;
    final octets = <int>[];
    for (final part in parts) {
      if (part.isEmpty || (part.length > 1 && part.startsWith('0'))) {
        return HostNetworkKind.invalid;
      }
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) {
        return HostNetworkKind.invalid;
      }
      octets.add(value);
    }
    return _isPrivateIpv4(octets[0], octets[1], octets[2], octets[3])
        ? HostNetworkKind.private
        : HostNetworkKind.public;
  }
  return HostNetworkKind.public;
}

bool isPrivateNetworkHost(String host) =>
    classifyHost(host) == HostNetworkKind.private;

HostNetworkKind classifyUriNetwork(Uri uri) => classifyHost(uri.host);

bool isPrivateNetworkUri(Uri uri) =>
    classifyUriNetwork(uri) == HostNetworkKind.private;

class LocalNetworkAccessException implements Exception {
  const LocalNetworkAccessException({
    required this.status,
    required this.message,
    this.invalidHost = false,
  });

  const LocalNetworkAccessException.denied()
    : this(
        status: LocalNetworkAccess.denied,
        message: '未授权本地网络权限，无法访问局域网地址；已保存的配置已保留，请在重试时授权或在系统设置中开启',
      );

  const LocalNetworkAccessException.unavailable()
    : this(
        status: LocalNetworkAccess.unavailable,
        message: '当前环境无法确认本地网络权限，未发起私网连接；已保存的配置已保留',
      );

  const LocalNetworkAccessException.invalidHost()
    : this(
        status: LocalNetworkAccess.unavailable,
        message: '地址主机名无效，无法判断是否属于本地网络；请检查地址后重试',
        invalidHost: true,
      );

  final LocalNetworkAccess status;
  final String message;
  final bool invalidHost;

  @override
  String toString() => message;
}

class LocalNetworkPermission {
  const LocalNetworkPermission({this.channel = defaultChannel});

  static const defaultChannel = MethodChannel('org.mewx.wenku8/network_status');
  static LocalNetworkPermission instance = const LocalNetworkPermission();

  final MethodChannel channel;

  LocalNetworkAccess _parse(String? raw) => switch (raw) {
    'granted' => LocalNetworkAccess.granted,
    'denied' => LocalNetworkAccess.denied,
    'not_required' => LocalNetworkAccess.notRequired,
    _ => LocalNetworkAccess.unavailable,
  };

  Future<LocalNetworkAccess> check() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return LocalNetworkAccess.unavailable;
    }
    try {
      return _parse(await channel.invokeMethod<String>('checkLocalNetwork'));
    } on PlatformException {
      return LocalNetworkAccess.unavailable;
    } on MissingPluginException {
      return LocalNetworkAccess.unavailable;
    }
  }

  Future<LocalNetworkAccess> request() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return LocalNetworkAccess.unavailable;
    }
    try {
      return _parse(await channel.invokeMethod<String>('requestLocalNetwork'));
    } on PlatformException {
      return LocalNetworkAccess.unavailable;
    } on MissingPluginException {
      return LocalNetworkAccess.unavailable;
    }
  }

  /// Ensures Android local-network access before connecting to [uri].
  /// Public hosts return immediately without invoking the platform channel.
  Future<void> ensureAccessForUri(Uri uri) async {
    switch (classifyUriNetwork(uri)) {
      case HostNetworkKind.public:
        return;
      case HostNetworkKind.invalid:
        throw const LocalNetworkAccessException.invalidHost();
      case HostNetworkKind.private:
        final current = await check();
        if (current == LocalNetworkAccess.granted ||
            current == LocalNetworkAccess.notRequired) {
          return;
        }
        if (current == LocalNetworkAccess.unavailable) {
          throw const LocalNetworkAccessException.unavailable();
        }
        final requested = await request();
        if (requested == LocalNetworkAccess.granted ||
            requested == LocalNetworkAccess.notRequired) {
          return;
        }
        if (requested == LocalNetworkAccess.unavailable) {
          throw const LocalNetworkAccessException.unavailable();
        }
        throw const LocalNetworkAccessException.denied();
    }
  }
}
