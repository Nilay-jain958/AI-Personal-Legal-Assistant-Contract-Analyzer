import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../config/constants.dart';
import '../models/chat_message.dart';
import '../models/chat_session.dart';
import '../services/api_service.dart';
import '../services/chat_history_service.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ApiService _apiService = ApiService();

  final List<ChatMessage> _messages = [];
  bool _isStreaming = false;
  StreamSubscription<String>? _streamSubscription;

  // History & Sessions state
  List<ChatSession> _historySessions = [];
  String _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
  String _currentSessionTitle = 'New Consultation';

  final List<String> _suggestedQuestions = [
    "What is the punishment for murder under BNS?",
    "What are my rights if arrested by police?",
    "What is the penalty for theft?",
    "Can police arrest without a warrant?",
    "How does bail work in criminal law?",
  ];

  @override
  void initState() {
    super.initState();
    _loadHistorySessions();
    _initWelcomeChat();
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _initWelcomeChat() {
    _messages.clear();
    _messages.add(
      ChatMessage(
        id: 'welcome',
        role: 'ai',
        content:
            "👋 **Namaste! I am LawAI**, your zero-hallucination assistant for Indian Law.\n\nAsk me any question regarding the **Bharatiya Nyaya Sanhita (BNS)**, constitutional rights, or Indian penal statutes.",
        timestamp: DateTime.now(),
      ),
    );
  }

  Future<void> _loadHistorySessions() async {
    final sessions = await ChatHistoryService.loadSessions();
    if (mounted) {
      setState(() {
        _historySessions = sessions;
      });
    }
  }

  void _startNewChat() {
    if (_isStreaming) {
      _stopStreaming();
    }
    setState(() {
      _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
      _currentSessionTitle = 'New Consultation';
      _initWelcomeChat();
    });
  }

  void _loadSession(ChatSession session) {
    if (_isStreaming) {
      _stopStreaming();
    }
    setState(() {
      _currentSessionId = session.id;
      _currentSessionTitle = session.title;
      _messages.clear();
      _messages.addAll(session.messages);
    });
    _scrollToBottom();
  }

  Future<void> _saveCurrentSession() async {
    final userMsgs = _messages.where((m) => m.isUser).toList();
    if (userMsgs.isEmpty) return;

    final session = ChatSession(
      id: _currentSessionId,
      title: _currentSessionTitle,
      updatedAt: DateTime.now(),
      messages: List.from(_messages),
    );

    await ChatHistoryService.saveSession(session);
    await _loadHistorySessions();
  }

  Future<void> _confirmDeleteSession(ChatSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Conversation?', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete "${session.title}"? This action cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ChatHistoryService.deleteSession(session.id);
      if (_currentSessionId == session.id) {
        _startNewChat();
      }
      await _loadHistorySessions();
    }
  }

  Future<void> _confirmClearAllHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Clear All History?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will permanently delete all saved chat conversations.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ChatHistoryService.clearAll();
      _startNewChat();
      await _loadHistorySessions();
      if (mounted) {
        Navigator.pop(context); // close drawer
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage([String? presetText]) async {
    final query = presetText ?? _textController.text.trim();
    if (query.isEmpty || _isStreaming) return;

    if (presetText == null) {
      _textController.clear();
    }

    // Assign session title from first question
    final hasUserMessages = _messages.any((m) => m.isUser);
    if (!hasUserMessages) {
      _currentSessionTitle = ChatHistoryService.generateTitle(query);
    }

    final userMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: 'user',
      content: query,
      timestamp: DateTime.now(),
    );

    final aiMessage = ChatMessage(
      id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
      role: 'ai',
      content: '',
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMessage);
      _messages.add(aiMessage);
      _isStreaming = true;
    });
    _scrollToBottom();

    // Prepare history for context
    final history = _messages
        .where((m) => m.id != userMessage.id && m.id != aiMessage.id && m.id != 'welcome')
        .map((m) => {
              'role': m.isUser ? 'user' : 'ai',
              'content': m.content,
            })
        .toList();

    try {
      final stream = _apiService.streamLegalQuery(
        question: query,
        userId: 'flutter_user_1',
        region: 'India',
        history: history,
      );

      _streamSubscription = stream.listen(
        (token) {
          if (!mounted) return;
          setState(() {
            aiMessage.content += token;
          });
          _scrollToBottom();
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            aiMessage.content = '⚠️ Connection error. Please make sure the LawAI backend is running.';
            _isStreaming = false;
          });
          _saveCurrentSession();
        },
        onDone: () {
          if (!mounted) return;
          setState(() {
            _isStreaming = false;
          });
          _streamSubscription = null;
          _saveCurrentSession();
          _scrollToBottom();
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          aiMessage.content = '⚠️ Connection error. Please make sure the LawAI backend is running.';
          _isStreaming = false;
        });
        _saveCurrentSession();
      }
    }
  }

  void _stopStreaming() {
    _streamSubscription?.cancel();
    _streamSubscription = null;
    if (mounted) {
      setState(() {
        _isStreaming = false;
      });
      _saveCurrentSession();
      _scrollToBottom();
    }
  }

  void _showSettingsDialog() {
    final controller = TextEditingController(text: AppConstants.apiBaseUrl.value);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Backend Server URL', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Change this if testing on physical phone or a remote server:',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.background,
                hintText: 'https://lawai-api-cswy.onrender.com',
                hintStyle: const TextStyle(color: Colors.white38),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentGold),
            onPressed: () {
              AppConstants.saveApiUrl(controller.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Save', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String _formatSessionDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0 && now.day == dt.day) {
      final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final minute = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return 'Today $hour:$minute $ampm';
    } else if (diff.inDays == 1 || (diff.inDays == 0 && now.day != dt.day)) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} days ago';
    } else {
      return '${dt.day}/${dt.month}/${dt.year}';
    }
  }

  Widget _buildHistoryDrawer() {
    return Drawer(
      backgroundColor: AppColors.surface,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.gavel, color: AppColors.accentGold, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Chat History',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.background,
                      foregroundColor: AppColors.accentGold,
                      side: const BorderSide(color: AppColors.accentGold, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text(
                      'New Consultation',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    onPressed: () {
                      Navigator.pop(context); // close drawer
                      _startNewChat();
                    },
                  ),
                ],
              ),
            ),
            const Divider(color: AppColors.card, height: 1),

            // Sessions list
            Expanded(
              child: _historySessions.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.chat_bubble_outline,
                                size: 48, color: AppColors.textSecondary.withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            const Text(
                              'No chat history yet',
                              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Your legal conversations will appear here so you can review them anytime.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _historySessions.length,
                      separatorBuilder: (context, _) =>
                          const Divider(color: AppColors.card, height: 1, indent: 16, endIndent: 16),
                      itemBuilder: (context, index) {
                        final session = _historySessions[index];
                        final isSelected = session.id == _currentSessionId;
                        return ListTile(
                          tileColor: isSelected ? AppColors.accentGold.withValues(alpha: 0.1) : Colors.transparent,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          leading: Icon(
                            isSelected ? Icons.chat : Icons.chat_outlined,
                            color: isSelected ? AppColors.accentGold : AppColors.textSecondary,
                            size: 20,
                          ),
                          title: Text(
                            session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            _formatSessionDate(session.updatedAt),
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppColors.textSecondary, size: 18),
                            tooltip: 'Delete Chat',
                            onPressed: () => _confirmDeleteSession(session),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            _loadSession(session);
                          },
                        );
                      },
                    ),
            ),

            // Bottom Clear All button
            if (_historySessions.isNotEmpty) ...[
              const Divider(color: AppColors.card, height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent.withValues(alpha: 0.8),
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear All History', style: TextStyle(fontSize: 13)),
                  onPressed: _confirmClearAllHistory,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: _buildHistoryDrawer(),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Chat History',
            icon: const Icon(Icons.history_rounded, color: AppColors.accentGold, size: 26),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: const Text(
          'LawAI India',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'New Chat',
            icon: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 26),
            onPressed: _startNewChat,
          ),
          IconButton(
            tooltip: 'Server Settings',
            icon: const Icon(Icons.settings, color: AppColors.textSecondary),
            onPressed: _showSettingsDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Suggested questions carousel (only visible at start)
          if (_messages.where((m) => m.isUser).isEmpty)
            Container(
              height: 48,
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _suggestedQuestions.length,
                separatorBuilder: (context, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final q = _suggestedQuestions[index];
                  return ActionChip(
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.card),
                    label: Text(
                      q,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
                    ),
                    onPressed: () => _sendMessage(q),
                  );
                },
              ),
            ),

          // Chat Messages List
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isLast = index == _messages.length - 1;
                final isActivelyStreaming = _isStreaming && isLast && !msg.isUser;
                return _buildMessageBubble(msg, isActivelyStreaming: isActivelyStreaming);
              },
            ),
          ),

          // Streaming Progress Indicator
          if (_isStreaming)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: AppColors.surface,
              child: const Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentGold),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'LawAI is researching verified statutes & citations...',
                      style: TextStyle(color: AppColors.accentGold, fontSize: 12, fontStyle: FontStyle.italic),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),

          // Input Bar & Disclaimer
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.card, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          style: const TextStyle(color: Colors.white),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: _isStreaming ? 'LawAI is responding...' : 'Ask any Indian Law question...',
                            hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: _isStreaming ? Colors.redAccent.shade700 : AppColors.accentGold,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(
                            _isStreaming ? Icons.stop_rounded : Icons.arrow_upward,
                            color: _isStreaming ? Colors.white : Colors.black,
                            size: 22,
                          ),
                          tooltip: _isStreaming ? 'Stop Responding' : 'Send',
                          onPressed: _isStreaming ? _stopStreaming : () => _sendMessage(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Disclaimer: LawAI provides legal information, not legal advice. Consult an advocate for legal action.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, {bool isActivelyStreaming = false}) {
    final isUser = msg.isUser;
    final isCrisis = msg.content.contains('IMMEDIATE LEGAL RIGHTS NOTICE');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: isCrisis ? AppColors.crisisRed : AppColors.accentGold,
              child: Icon(
                isCrisis ? Icons.warning_amber_rounded : Icons.balance,
                size: 18,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.userBubble
                    : (isCrisis ? AppColors.crisisBackground : AppColors.aiBubble),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: isUser ? const Radius.circular(16) : const Radius.circular(4),
                  bottomRight: isUser ? const Radius.circular(4) : const Radius.circular(16),
                ),
                border: isCrisis ? Border.all(color: AppColors.crisisRed, width: 1.5) : null,
              ),
              child: isUser
                  ? Text(
                      msg.content,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    )
                  : (msg.content.isEmpty
                      ? const Text('...', style: TextStyle(color: AppColors.textSecondary))
                      : ClipRect(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth == 0 || constraints.maxWidth.isInfinite) {
                                return const SizedBox.shrink();
                              }
                              return MarkdownBody(
                                data: msg.content,
                                selectable: !isActivelyStreaming,
                                softLineBreak: true,
                                styleSheet: MarkdownStyleSheet(
                                  p: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5, height: 1.5),
                                  strong: const TextStyle(
                                    color: AppColors.accentGold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  em: const TextStyle(color: AppColors.textPrimary, fontStyle: FontStyle.italic),
                                  h1: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                  h2: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                  h3: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                  listBullet: const TextStyle(color: AppColors.accentGold, fontSize: 14.5),
                                  blockquote: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                                  blockquoteDecoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(6),
                                    border: const Border(
                                      left: BorderSide(color: AppColors.accentGold, width: 3),
                                    ),
                                  ),
                                  code: const TextStyle(
                                    color: AppColors.accentCyan,
                                    backgroundColor: Colors.transparent,
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                  ),
                                  codeblockDecoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              );
                            },
                          ),
                        )),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 10),
            const CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.surface,
              child: Icon(Icons.person, size: 18, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }
}
