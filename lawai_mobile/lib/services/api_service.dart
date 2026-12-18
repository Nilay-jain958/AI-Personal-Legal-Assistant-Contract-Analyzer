import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/constants.dart';

class ApiService {
  String get baseUrl => AppConstants.apiBaseUrl.value;

  /// Check server health
  Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/'))
          .timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Streams legal response from FastAPI via Server-Sent Events (SSE)
  Stream<String> streamLegalQuery({
    required String question,
    required String userId,
    required String region,
    List<Map<String, String>> history = const [],
  }) async* {
    final client = http.Client();
    try {
      final request = http.Request(
        'POST',
        Uri.parse('$baseUrl/legal-query?stream=true'),
      );

      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode({
        'user_id': userId,
        'region': region,
        'question': question,
        'history': history,
      });

      final response = await client.send(request);

      if (response.statusCode != 200) {
        yield '⚠️ Server returned error status: ${response.statusCode}';
        return;
      }

      String buffer = '';
      await for (final chunk in response.stream.transform(utf8.decoder)) {
        buffer += chunk;
        final lines = buffer.split('\n');
        // Keep the last partial line in buffer
        buffer = lines.removeLast();

        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.startsWith('data: ')) {
            final jsonStr = trimmed.substring(6).trim();
            if (jsonStr.isNotEmpty) {
              try {
                final decoded = jsonDecode(jsonStr);
                if (decoded is Map && decoded.containsKey('text')) {
                  final text = decoded['text'] as String;
                  if (text.isNotEmpty) {
                    yield text;
                  }
                }
              } catch (_) {
                // Ignore incomplete JSON chunks
              }
            }
          }
        }
      }
    } catch (e) {
      yield '\n\n*(Error connecting to LawAI server: $e)*';
    } finally {
      client.close();
    }
  }

  /// Uploads contract PDF and streams back analysis
  Stream<String> analyzeContract({
    required List<int> fileBytes,
    required String filename,
    required String question,
  }) async* {
    final client = http.Client();
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/analyze-contract'),
      );

      request.fields['question'] = question;
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: filename,
        ),
      );

      final response = await client.send(request);

      if (response.statusCode != 200) {
        yield '⚠️ Analysis request failed with status: ${response.statusCode}';
        return;
      }

      String buffer = '';
      await for (final chunk in response.stream.transform(utf8.decoder)) {
        buffer += chunk;
        final lines = buffer.split('\n');
        buffer = lines.removeLast();

        for (final line in lines) {
          final trimmed = line.trim();
          if (trimmed.startsWith('data: ')) {
            final jsonStr = trimmed.substring(6).trim();
            if (jsonStr.isNotEmpty) {
              try {
                final decoded = jsonDecode(jsonStr);
                if (decoded is Map && decoded.containsKey('text')) {
                  yield decoded['text'] as String;
                }
              } catch (_) {}
            }
          }
        }
      }
    } catch (e) {
      yield '\n\n*(Error analyzing contract: $e)*';
    } finally {
      client.close();
    }
  }

  /// Fetches indexed laws for the law library screen
  Future<List<Map<String, dynamic>>> fetchIndexedLaws() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/laws'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['laws'] is List) {
          return List<Map<String, dynamic>>.from(data['laws']);
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
