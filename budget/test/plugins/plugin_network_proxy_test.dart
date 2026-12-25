import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpHeaders extends Fake implements HttpHeaders {
  final Map<String, List<String>> _map = {};

  @override
  ContentType? contentType = ContentType.json;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = [value.toString()];
  }
}

class _FakeHttpResponse extends Fake implements HttpClientResponse {
  @override
  final int statusCode;
  final List<List<int>> _chunks;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  _FakeHttpResponse(this.statusCode, this._chunks);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(_chunks).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;
}

class _FakeHttpRequest extends Fake implements HttpClientRequest {
  final _FakeHttpResponse _response;
  @override
  bool followRedirects = true;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  _FakeHttpRequest(this._response);

  @override
  Future<HttpClientResponse> close() async => _response;
}

class _FakeHttpClient extends Fake implements HttpClient {
  final _FakeHttpResponse _response;
  @override
  Duration? connectionTimeout;
  @override
  bool autoUncompress = true;

  _FakeHttpClient(this._response);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpRequest(_response);

  @override
  void close({bool force = false}) {}
}

void main() {
  group('PluginNetworkProxy', () {
    test('allows valid HTTPS GET to allowlisted domain with public IP', () async {
      final proxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        dnsLookup: (_) async => [InternetAddress('13.114.40.48')],
        httpClientFactory: () => _FakeHttpClient(
          _FakeHttpResponse(200, [utf8.encode('{"price":"95000"}')]),
        ),
      );

      final res = await proxy.get('https://api.binance.com/api/v3/ticker/price');
      expect(res['status'], 200);
      expect(res['body'], '{"price":"95000"}');
    });

    test('blocks non-HTTPS, custom ports, userinfo, and unlisted domains', () async {
      final proxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        dnsLookup: (_) async => [InternetAddress('13.114.40.48')],
      );

      for (final badUrl in [
        'http://api.binance.com/api/v3/time',
        'https://api.binance.com:8443/api/v3/time',
        'https://user:pass@api.binance.com/api/v3/time',
        'https://api.coingecko.com/api/v3/ping',
        'https://sub.api.binance.com/api/v3/time',
      ]) {
        await expectLater(
          () => proxy.get(badUrl),
          throwsA(isA<PluginNetworkException>()),
          reason: 'Should block $badUrl',
        );
      }
    });

    test('blocks private, loopback, link-local, CGNAT, and IPv6 private IPs', () async {
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('8.8.8.8')), isTrue);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('127.0.0.1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('10.0.0.1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('172.16.5.4')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('192.168.1.10')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('169.254.169.254')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('100.64.0.1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('::1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('fc00::1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('fe80::1')), isFalse);
      expect(PluginNetworkProxy.isPublicAddress(InternetAddress('::ffff:127.0.0.1')), isFalse);

      final proxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        dnsLookup: (_) async => [InternetAddress('192.168.1.1')],
      );
      await expectLater(
        () => proxy.get('https://api.binance.com/api/v3/time'),
        throwsA(
          isA<PluginNetworkException>()
              .having((e) => e.code, 'code', 'PRIVATE_IP_BLOCKED'),
        ),
      );
    });

    test('blocks HTTP redirects', () async {
      final proxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        dnsLookup: (_) async => [InternetAddress('13.114.40.48')],
        httpClientFactory: () => _FakeHttpClient(_FakeHttpResponse(302, const [])),
      );
      await expectLater(
        () => proxy.get('https://api.binance.com/redirect'),
        throwsA(
          isA<PluginNetworkException>()
              .having((e) => e.code, 'code', 'REDIRECT_BLOCKED'),
        ),
      );
    });

    test('enforces response byte cap and rate limit', () async {
      final bigProxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        maxResponseBytes: 64,
        dnsLookup: (_) async => [InternetAddress('13.114.40.48')],
        httpClientFactory: () => _FakeHttpClient(
          _FakeHttpResponse(200, [Uint8List(40), Uint8List(40)]),
        ),
      );
      await expectLater(
        () => bigProxy.get('https://api.binance.com/big'),
        throwsA(
          isA<PluginNetworkException>()
              .having((e) => e.code, 'code', 'RESPONSE_TOO_LARGE'),
        ),
      );

      DateTime now = DateTime(2026, 12, 25, 10, 0, 0);
      final rateProxy = PluginNetworkProxy(
        allowedDomains: const ['api.binance.com'],
        maxRequestsPerMinute: 2,
        clock: () => now,
        dnsLookup: (_) async => [InternetAddress('13.114.40.48')],
        httpClientFactory: () => _FakeHttpClient(
          _FakeHttpResponse(200, [utf8.encode('{}')]),
        ),
      );
      await rateProxy.get('https://api.binance.com/1');
      await rateProxy.get('https://api.binance.com/2');
      await expectLater(
        () => rateProxy.get('https://api.binance.com/3'),
        throwsA(
          isA<PluginNetworkException>()
              .having((e) => e.code, 'code', 'RATE_LIMITED'),
        ),
      );
      now = now.add(const Duration(seconds: 61));
      final after = await rateProxy.get('https://api.binance.com/4');
      expect(after['status'], 200);
    });
  });
}
