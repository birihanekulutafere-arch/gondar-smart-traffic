import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../config/app_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  static String? _token;

  static void setToken(String token) {
    _token = token;
  }

  static void clearToken() {
    _token = null;
  }

  static Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static Map<String, String> get _authOnlyHeaders {
    final headers = <String, String>{};
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  static Future<dynamic> get(String path) async {
    _validateBaseUrl();
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    try {
      final response = await http.get(uri, headers: _headers);
      return _handleResponse(response);
    } on http.ClientException catch (e) {
      throw ApiException(0, 'Network error: $e');
    } catch (e) {
      throw ApiException(0, 'Request failed: $e');
    }
  }

  static Future<dynamic> post(String path,
      {Map<String, dynamic>? body}) async {
    _validateBaseUrl();
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    try {
      final response = await http.post(
        uri,
        headers: _headers,
        body: body != null ? jsonEncode(body) : null,
      );
      return _handleResponse(response);
    } on http.ClientException catch (e) {
      throw ApiException(0, 'Network error: $e');
    } catch (e) {
      throw ApiException(0, 'Request failed: $e');
    }
  }

  static Future<dynamic> put(String path,
      {Map<String, dynamic>? body}) async {
    _validateBaseUrl();
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    try {
      final response = await http.put(
        uri,
        headers: _headers,
        body: body != null ? jsonEncode(body) : null,
      );
      return _handleResponse(response);
    } on http.ClientException catch (e) {
      throw ApiException(0, 'Network error: $e');
    } catch (e) {
      throw ApiException(0, 'Request failed: $e');
    }
  }

  static Future<dynamic> delete(String path) async {
    _validateBaseUrl();
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    try {
      final response = await http.delete(uri, headers: _headers);
      return _handleResponse(response);
    } on http.ClientException catch (e) {
      throw ApiException(0, 'Network error: $e');
    } catch (e) {
      throw ApiException(0, 'Request failed: $e');
    }
  }

  /// Upload raw bytes as multipart/form-data.
  ///
  /// Uses [http.MultipartFile.fromBytes] which works on both web and native.
  /// Pass [mimeType] as "image/jpeg" or "image/png".
  static Future<dynamic> postMultipartBytes(
    String path,
    Uint8List bytes,
    String filename,
    String fieldName, {
    String mimeType = 'image/jpeg',
  }) async {
    _validateBaseUrl();
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    try {
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_authOnlyHeaders);
      final parts = mimeType.split('/');
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
          contentType: MediaType(
            parts.isNotEmpty ? parts[0] : 'image',
            parts.length > 1 ? parts[1] : 'jpeg',
          ),
        ),
      );
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } on http.ClientException catch (e) {
      throw ApiException(0, 'Network error: $e');
    } catch (e) {
      throw ApiException(0, 'Upload failed: $e');
    }
  }

  static dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }
    var message = 'An error occurred (HTTP ${response.statusCode})';
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body.containsKey('detail')) {
        message = body['detail'].toString();
      }
    } catch (_) {}
    throw ApiException(response.statusCode, message);
  }

  static void _validateBaseUrl() {
    final uri = Uri.tryParse(AppConfig.baseUrl);
    if (uri == null || !uri.scheme.startsWith('http')) {
      throw ApiException(
          0, 'Invalid API base URL: ${AppConfig.baseUrl}');
    }
  }
}