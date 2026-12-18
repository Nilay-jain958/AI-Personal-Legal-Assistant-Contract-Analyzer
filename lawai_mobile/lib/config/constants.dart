import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppConstants {
  // Supabase Configuration
  static const String supabaseUrl = 'https://gihnadsuegnpwvkwvatd.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdpaG5hZHN1ZWducHd2a3d2YXRkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTAzMjQzMzMsImV4cCI6MjEwNTkwMDMzM30.tOLoWcDA-gTfMD1RvisKNyi--X_aBhiS8-DLCnxFahI';

  // SharedPreferences key for persisting the API URL
  static const String _apiUrlKey = 'lawai_api_base_url';

  // FastAPI Base URL resolution
  // Cloud backend (Render) — default for Web, Android, and iOS
  // Desktop (Windows/macOS/Linux): http://127.0.0.1:8000 (can be overridden in Settings)
  static String defaultBaseUrl = (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)
      ? 'https://lawai-api-cswy.onrender.com' // Render cloud backend
      : 'http://127.0.0.1:8000';

  // ValueNotifier so users can change IP dynamically if their Wi-Fi IP changes
  static final ValueNotifier<String> apiBaseUrl = ValueNotifier<String>(defaultBaseUrl);

  /// Call this once at app startup (in main()) to load the saved URL from disk.
  static Future<void> loadSavedApiUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_apiUrlKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      apiBaseUrl.value = savedUrl;
    }
  }

  /// Call this whenever the user changes the URL in settings to persist it.
  static Future<void> saveApiUrl(String url) async {
    apiBaseUrl.value = url;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiUrlKey, url);
  }
}

class AppColors {
  // Premium Legal Dark/Midnight Palette
  static const Color background = Color(0xFF0A1128); // Deep Navy
  static const Color surface = Color(0xFF101F42); // Elevated Slate Navy
  static const Color card = Color(0xFF1C2D5A); // Chat Bubble / Card
  static const Color accentGold = Color(0xFFD4AF37); // Classic Legal Gold
  static const Color accentCyan = Color(0xFF00ADB5); // Vibrant Cyan Accent
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color userBubble = Color(0xFF1E3A8A); // Blue 900
  static const Color aiBubble = Color(0xFF172554); // Slate Blue
  static const Color crisisRed = Color(0xFFDC2626);
  static const Color crisisBackground = Color(0xFF450A0A);
}
