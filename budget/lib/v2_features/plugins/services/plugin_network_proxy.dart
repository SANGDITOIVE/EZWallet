import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class PluginNetworkException implements Exception {
  final String code;
  final String message;

  const PluginNetworkException(this.code, this.message);

  @override
  String toString() => 'PluginNetworkException($code): $message';
}

/// Host-enforced HTTPS GET proxy for Phase 1 plugins.
///
/// The WebView sandbox itself remains 100% offline (`connect-src 'none'`).
/// Plugins holding `network.public` can only issue requests via the JS bridge
/// `http.get` method, which passes through these strict host checks:
/// - HTTPS scheme, no userinfo, port 443 only, exact domain allowlist
/// - Sliding-window per-plugin rate limit
/// - DNS resolution SSRF check blocking all non-public IPv4/IPv6 ranges
/// - `followRedirects = false` (blocks redirect bypasses)
/// - Connect & request timeouts + hard streaming response byte cap
class PluginNetworkProxy {
  static const int maxUrlLength = 1024;
  static const Duration _rateWindow = Duration(minutes: 1);

  final Set<String> allowedDomains;
  final HttpClient Function() _httpClientFactory;
  final Future<List<InternetAddress>> Function(String host) _dnsLookup;
  final DateTime Function() _clock;
  final int maxRequestsPerMinute;
  final int maxResponseBytes;
  final Duration connectTimeout;
  final Duration requestTimeout;

  final Queue<DateTime> _requestTimestamps = Queue<DateTime>();

  PluginNetworkProxy({
    required Iterable<String> allowedDomains,
    HttpClient Function()? httpClientFactory,
    Future<List<InternetAddress>> Function(String host)? dnsLookup,
    DateTime Function()? clock,
    this.maxRequestsPerMinute = 30,
    this.maxResponseBytes = 256 * 1024,
    this.connectTimeout = const Duration(seconds: 8),
    this.requestTimeout = const Duration(seconds: 10),
  })  : allowedDomains = Set.unmodifiable(
          allowedDomains.map((d) => d.trim().toLowerCase()).where((d) => d.isNotEmpty),
        ),
        _httpClientFactory = httpClientFactory ?? HttpClient.new,
        _dnsLookup = dnsLookup ?? _defaultDnsLookup,
        _clock = clock ?? DateTime.now;

  static Future<List<InternetAddress>> _defaultDnsLookup(String host) {
    return InternetAddress.lookup(host);
  }

  /// Validates and executes a host-proxied HTTPS GET request returning an image
  /// encoded as a base64 `data:` URI (capped at [maxBytes], default 512 KB).
  /// Used by official signed plugins (e.g. VietQR images) without loosening
  /// WebView CSP (`img-src`/`connect-src`).
  Future<Map<String, dynamic>> getImageDataUrl(
    String rawUrl, {
    int maxBytes = 512 * 1024,
  }) async {
    final uri = _validateAndParseUri(rawUrl);
    _enforceRateLimit();
    await _ensurePublicDns(uri.host.toLowerCase());

    final client = _httpClientFactory();
    client.connectionTimeout = connectTimeout;
    client.autoUncompress = true;

    try {
      return await _performGetImage(client, uri, maxBytes: maxBytes)
          .timeout(requestTimeout);
    } on PluginNetworkException {
      rethrow;
    } on TimeoutException {
      throw const PluginNetworkException(
        'TIMEOUT',
        'Yêu cầu ảnh vượt quá thời gian chờ.',
      );
    } catch (e) {
      throw PluginNetworkException(
        'NETWORK_ERROR',
        'Lỗi tải ảnh: $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Validates and executes a host-proxied HTTPS GET request.
  Future<Map<String, dynamic>> get(String rawUrl) async {
    final uri = _validateAndParseUri(rawUrl);
    _enforceRateLimit();
    await _ensurePublicDns(uri.host.toLowerCase());

    final client = _httpClientFactory();
    client.connectionTimeout = connectTimeout;
    client.autoUncompress = true;

    try {
      final result = await _performGet(client, uri).timeout(requestTimeout);
      return result;
    } on PluginNetworkException {
      rethrow;
    } on TimeoutException {
      throw const PluginNetworkException(
        'TIMEOUT',
        'Yêu cầu mạng vượt quá thời gian chờ.',
      );
    } catch (e) {
      throw PluginNetworkException(
        'NETWORK_ERROR',
        'Lỗi kết nối mạng: $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  Uri _validateAndParseUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.length > maxUrlLength) {
      throw const PluginNetworkException(
        'INVALID_URL',
        'URL rỗng hoặc vượt quá độ dài tối đa 1024 ký tự.',
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw PluginNetworkException(
        'INVALID_URL',
        'URL không hợp lệ: $trimmed',
      );
    }
    if (uri.scheme.toLowerCase() != 'https') {
      throw const PluginNetworkException(
        'DOMAIN_NOT_ALLOWED',
        'Chỉ cho phép giao thức HTTPS.',
      );
    }
    if (uri.userInfo.isNotEmpty) {
      throw const PluginNetworkException(
        'INVALID_URL',
        'URL không được chứa thông tin đăng nhập (userinfo).',
      );
    }
    if (uri.hasPort && uri.port != 443) {
      throw PluginNetworkException(
        'DOMAIN_NOT_ALLOWED',
        'Chỉ cho phép cổng HTTPS 443 (nhận cổng ${uri.port}).',
      );
    }

    final host = uri.host.toLowerCase();
    if (!allowedDomains.contains(host)) {
      throw PluginNetworkException(
        'DOMAIN_NOT_ALLOWED',
        'Tên miền "$host" không nằm trong danh sách được phép của plugin.',
      );
    }
    return uri;
  }

  Future<void> _ensurePublicDns(String host) async {
    final List<InternetAddress> addresses;
    try {
      addresses = await _dnsLookup(host).timeout(connectTimeout);
    } on TimeoutException {
      throw const PluginNetworkException(
        'TIMEOUT',
        'Hết thời gian phân giải tên miền.',
      );
    } catch (e) {
      throw PluginNetworkException(
        'DNS_ERROR',
        'Không thể phân giải tên miền "$host": $e',
      );
    }
    if (addresses.isEmpty) {
      throw PluginNetworkException(
        'DNS_ERROR',
        'Không tìm thấy địa chỉ IP cho "$host".',
      );
    }
    for (final addr in addresses) {
      if (!isPublicAddress(addr)) {
        throw PluginNetworkException(
          'PRIVATE_IP_BLOCKED',
          'Chặn kết nối tới địa chỉ IP nội bộ/không công khai (${addr.address}).',
        );
      }
    }
  }

  Future<Map<String, dynamic>> _performGetImage(
    HttpClient client,
    Uri uri, {
    required int maxBytes,
  }) async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(
      HttpHeaders.acceptHeader,
      'image/png, image/jpeg, image/webp',
    );
    request.headers.set(HttpHeaders.userAgentHeader, 'EZWallet-PluginProxy/1.0');

    final response = await request.close();
    final status = response.statusCode;

    if (status >= 300 && status < 400) {
      try {
        await response.drain<void>();
      } catch (_) {}
      throw PluginNetworkException(
        'REDIRECT_BLOCKED',
        'Đã chặn chuyển hướng HTTP ($status).',
      );
    }
    if (status < 200 || status >= 300) {
      try {
        await response.drain<void>();
      } catch (_) {}
      throw PluginNetworkException(
        'HTTP_ERROR',
        'Không tải được ảnh (HTTP $status).',
      );
    }

    final mime = (response.headers.contentType?.mimeType ?? '').toLowerCase();
    const allowedMimes = {'image/png', 'image/jpeg', 'image/jpg', 'image/webp'};
    if (!allowedMimes.contains(mime)) {
      try {
        await response.drain<void>();
      } catch (_) {}
      throw PluginNetworkException(
        'INVALID_CONTENT_TYPE',
        'Định dạng ảnh không hợp lệ ($mime).',
      );
    }

    final contentLen = response.contentLength;
    if (contentLen > maxBytes) {
      try {
        await response.drain<void>();
      } catch (_) {}
      throw PluginNetworkException(
        'RESPONSE_TOO_LARGE',
        'Ảnh vượt quá giới hạn ${maxBytes ~/ 1024} KB.',
      );
    }

    final builder = BytesBuilder(copy: false);
    int totalBytes = 0;
    await for (final chunk in response) {
      totalBytes += chunk.length;
      if (totalBytes > maxBytes) {
        throw PluginNetworkException(
          'RESPONSE_TOO_LARGE',
          'Ảnh vượt quá giới hạn ${maxBytes ~/ 1024} KB.',
        );
      }
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    final safeMime = mime == 'image/jpg' ? 'image/jpeg' : mime;
    return {
      'status': status,
      'dataUrl': 'data:$safeMime;base64,${base64Encode(bytes)}',
      'contentType': safeMime,
      'bytes': bytes.length,
    };
  }

  Future<Map<String, dynamic>> _performGet(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.userAgentHeader, 'EZWallet-PluginProxy/1.0');

    final response = await request.close();
    final status = response.statusCode;

    if (status >= 300 && status < 400) {
      // Never follow redirects to avoid escaping the domain/SSRF checks.
      try {
        await response.drain<void>();
      } catch (_) {}
      throw PluginNetworkException(
        'REDIRECT_BLOCKED',
        'Đã chặn chuyển hướng HTTP ($status).',
      );
    }

    final builder = BytesBuilder(copy: false);
    int totalBytes = 0;
    await for (final chunk in response) {
      totalBytes += chunk.length;
      if (totalBytes > maxResponseBytes) {
        throw PluginNetworkException(
          'RESPONSE_TOO_LARGE',
          'Phản hồi vượt quá giới hạn $maxResponseBytes bytes.',
        );
      }
      builder.add(chunk);
    }

    final body = utf8.decode(builder.takeBytes(), allowMalformed: true);
    return {
      'status': status,
      'body': body,
      'contentType': response.headers.contentType?.mimeType ?? 'text/plain',
    };
  }

  void _enforceRateLimit() {
    final now = _clock();
    while (_requestTimestamps.isNotEmpty &&
        now.difference(_requestTimestamps.first) >= _rateWindow) {
      _requestTimestamps.removeFirst();
    }
    if (_requestTimestamps.length >= maxRequestsPerMinute) {
      throw PluginNetworkException(
        'RATE_LIMITED',
        'Vượt quá giới hạn $maxRequestsPerMinute yêu cầu/phút. Vui lòng thử lại sau.',
      );
    }
    _requestTimestamps.addLast(now);
  }

  /// Returns `true` only if [address] is a globally routable public IP.
  static bool isPublicAddress(InternetAddress address) {
    if (address.isLoopback || address.isLinkLocal || address.isMulticast) {
      return false;
    }
    final raw = address.rawAddress;
    if (address.type == InternetAddressType.IPv4) {
      return _isPublicIpv4Bytes(raw);
    }
    if (address.type == InternetAddressType.IPv6) {
      return _isPublicIpv6Bytes(raw);
    }
    return false;
  }

  static bool _isPublicIpv4Bytes(Uint8List b) {
    if (b.length != 4) return false;
    final b0 = b[0];
    final b1 = b[1];
    // 0.0.0.0/8 (unspecified/current network)
    if (b0 == 0) return false;
    // 10.0.0.0/8 (RFC1918)
    if (b0 == 10) return false;
    // 100.64.0.0/10 (CGNAT)
    if (b0 == 100 && b1 >= 64 && b1 <= 127) return false;
    // 127.0.0.0/8 (loopback)
    if (b0 == 127) return false;
    // 169.254.0.0/16 (link-local)
    if (b0 == 169 && b1 == 254) return false;
    // 172.16.0.0/12 (RFC1918)
    if (b0 == 172 && b1 >= 16 && b1 <= 31) return false;
    // 192.168.0.0/16 (RFC1918)
    if (b0 == 192 && b1 == 168) return false;
    // 224.0.0.0/4 (multicast) & 240.0.0.0/4 (reserved/broadcast)
    if (b0 >= 224) return false;
    return true;
  }

  static bool _isPublicIpv6Bytes(Uint8List b) {
    if (b.length != 16) return false;
    // Unspecified (::) or loopback (::1)
    bool allZeroPrefix = true;
    for (int i = 0; i < 15; i++) {
      if (b[i] != 0) {
        allZeroPrefix = false;
        break;
      }
    }
    if (allZeroPrefix && (b[15] == 0 || b[15] == 1)) return false;

    // IPv4-mapped IPv6 (::ffff:a.b.c.d) — validate embedded IPv4 bytes.
    bool isV4Mapped = true;
    for (int i = 0; i < 10; i++) {
      if (b[i] != 0) {
        isV4Mapped = false;
        break;
      }
    }
    if (isV4Mapped && b[10] == 0xff && b[11] == 0xff) {
      return _isPublicIpv4Bytes(Uint8List.sublistView(b, 12, 16));
    }

    // Unique local fc00::/7
    if ((b[0] & 0xfe) == 0xfc) return false;
    // Link-local fe80::/10
    if (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) return false;
    // Multicast ff00::/8
    if (b[0] == 0xff) return false;

    return true;
  }
}
