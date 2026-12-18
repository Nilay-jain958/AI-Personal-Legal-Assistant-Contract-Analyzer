class ChatMessage {
  final String id;
  final String role; // 'user' or 'ai'
  String content;
  final DateTime timestamp;
  final bool isCrisis;

  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.isCrisis = false,
  });

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'isCrisis': isCrisis,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
        role: json['role'] as String? ?? 'ai',
        content: json['content'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
        isCrisis: json['isCrisis'] as bool? ?? false,
      );
}
