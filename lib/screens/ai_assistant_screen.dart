import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../services/ai_service.dart';

class AIAssistantScreen extends StatefulWidget {
  const AIAssistantScreen({super.key});

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final _inputController  = TextEditingController();
  final _scrollController = ScrollController();
  final List<Map<String, String>> _history  = [];
  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      text  : "Hey! 👋 I'm your FinMate AI assistant.\n\nI can see your real transactions, budgets, goals, and bills. Ask me anything — even casually like \"bro can I afford a new phone?\" 😄",
      isUser: false,
    ),
  ];

  bool _isLoading = false;
  final List<String> _suggestions = AIService.getSuggestedPrompts();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isLoading) return;

    setState(() {
      _messages.add(_ChatMessage(text: trimmed, isUser: true));
      _isLoading = true;
    });

    _inputController.clear();
    _scrollToBottom();
    _history.add({'role': 'user', 'content': trimmed});

    try {
      final reply = await AIService.sendMessage(trimmed, _history);
      _history.add({'role': 'assistant', 'content': reply});

      if (mounted) {
        setState(() {
          _messages.add(_ChatMessage(text: reply, isUser: false));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(const _ChatMessage(
              text: '⚠️ Something went wrong. Please try again.', isUser: false));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve   : Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Gradient header ──
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.navyGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
            child: FadeSlideIn(
              child: Row(
                children: [
                  // ── ADDED: Back button ──
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.smart_toy_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('FinMate AI',
                            style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800,
                              color: Colors.white,
                            )),
                        Row(children: [
                          Container(
                            width: 8, height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.income, shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: const Text(
                              'Online • Knows your finances',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: TextStyle(fontSize: 12, color: Colors.white60),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                  
                ],
              ),
            ),
          ),

          // ── Messages ──
          Expanded(
            child: ListView.builder(
              controller  : _scrollController,
              physics     : const BouncingScrollPhysics(),
              padding     : const EdgeInsets.fromLTRB(16, 16, 16, 8),
              itemCount   : _messages.length + (_isLoading ? 1 : 0),
              itemBuilder : (context, index) {
                if (_isLoading && index == _messages.length) {
                  return const _TypingBubble();
                }
                return FadeSlideIn(
                  duration: const Duration(milliseconds: 300),
                  child: _ChatBubble(message: _messages[index]),
                );
              },
            ),
          ),

          // ── Suggestion chips ──
          if (_messages.length <= 2)
            Container(
              height: 50,
              margin: const EdgeInsets.only(bottom: 4),
              child: ListView.separated(
                scrollDirection : Axis.horizontal,
                padding         : const EdgeInsets.symmetric(horizontal: 16),
                itemCount       : _suggestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return AnimatedTap(
                    onTap: () => _sendMessage(_suggestions[index]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: AppColors.accentGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppColors.accentShadow,
                      ),
                      child: Text(_suggestions[index],
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  );
                },
              ),
            ),

          // ── Input bar ──
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16, offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller     : _inputController,
                      enabled        : !_isLoading,
                      maxLines       : null,
                      textInputAction: TextInputAction.send,
                      onSubmitted    : _sendMessage,
                      decoration: InputDecoration(
                        hintText: _isLoading
                            ? 'FinMate is thinking...'
                            : 'Ask me anything...',
                        hintStyle: const TextStyle(
                            color: AppColors.textHint, fontSize: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide  : BorderSide.none,
                        ),
                        filled        : true,
                        fillColor     : AppColors.inputFill,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedTap(
                    onTap: _isLoading
                        ? null
                        : () => _sendMessage(_inputController.text),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        gradient: _isLoading ? null : AppColors.navyGradient,
                        color   : _isLoading ? AppColors.inputFill : null,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _isLoading ? [] : AppColors.navyShadow,
                      ),
                      child: Icon(
                        Icons.send_rounded,
                        color: _isLoading ? AppColors.textHint : Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool   isUser;
  const _ChatMessage({required this.text, required this.isUser});
}

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: EdgeInsets.only(
          bottom: 12,
          left  : message.isUser ? 48 : 0,
          right : message.isUser ? 0 : 48,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient   : message.isUser ? AppColors.navyGradient : null,
          color      : message.isUser ? null : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft    : const Radius.circular(18),
            topRight   : const Radius.circular(18),
            bottomLeft : Radius.circular(message.isUser ? 18 : 4),
            bottomRight: Radius.circular(message.isUser ? 4 : 18),
          ),
          boxShadow: message.isUser ? AppColors.navyShadow : AppColors.cardShadow,
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color   : message.isUser ? Colors.white : AppColors.textPrimary,
            fontSize: 14, height: 1.5,
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>>   _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) => AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true, period: const Duration(milliseconds: 800)));

    _animations = List.generate(3, (i) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) _controllers[i].forward();
      });
      return Tween<double>(begin: 0, end: -6).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin  : const EdgeInsets.only(bottom: 12),
        padding : const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color      : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft    : Radius.circular(18), topRight: Radius.circular(18),
            bottomRight: Radius.circular(18), bottomLeft: Radius.circular(4),
          ),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children    : List.generate(3, (i) => AnimatedBuilder(
            animation: _animations[i],
            builder  : (_, __) => Transform.translate(
              offset: Offset(0, _animations[i].value),
              child : Container(
                width : 8, height: 8,
                margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          )),
        ),
      ),
    );
  }
}
