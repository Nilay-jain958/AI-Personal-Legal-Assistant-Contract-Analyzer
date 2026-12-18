import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_session.dart';

class ChatHistoryService {
  static const String _key = 'lawai_chat_sessions';

  /// Load all saved chat sessions, newest first
  static Future<List<ChatSession>> loadSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return [];

      final List<dynamic> decoded = jsonDecode(raw);
      final sessions = decoded
          .map((item) => ChatSession.fromJson(item as Map<String, dynamic>))
          .toList();
      sessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return sessions;
    } catch (_) {
      return [];
    }
  }

  /// Save or update a session in persistent storage
  static Future<void> saveSession(ChatSession session) async {
    try {
      final sessions = await loadSessions();
      final index = sessions.indexWhere((s) => s.id == session.id);
      if (index >= 0) {
        sessions[index] = session;
      } else {
        sessions.insert(0, session);
      }
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(sessions.map((s) => s.toJson()).toList());
      await prefs.setString(_key, raw);
    } catch (_) {}
  }

  /// Delete a specific session by ID
  static Future<void> deleteSession(String sessionId) async {
    try {
      final sessions = await loadSessions();
      sessions.removeWhere((s) => s.id == sessionId);
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(sessions.map((s) => s.toJson()).toList());
      await prefs.setString(_key, raw);
    } catch (_) {}
  }

  /// Clear all chat history
  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }

  /// Generate a short human-readable title from the first question
  static String generateTitle(String question) {
    final cleaned = question.trim().replaceAll('\n', ' ');
    if (cleaned.length <= 42) return cleaned;
    return '${cleaned.substring(0, 40)}...';
  }
}
