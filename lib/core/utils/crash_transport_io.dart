import 'dart:convert';
import 'dart:io';

// Gene - Dec, 25, 2026: best-effort HTTPS POST for production crash payloads on mobile
Future<void> sendCrashPayload(String url, Map<String, Object?> payload) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final req = await client.postUrl(uri);
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(payload));
    final res = await req.close().timeout(const Duration(seconds: 5));
    await res.drain<void>();
  } catch (_) {
    // Never throw from the crash reporter.
  } finally {
    client.close(force: true);
  }
}
