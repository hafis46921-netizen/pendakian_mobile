import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../theme/app_theme.dart';
import '../models/chatbot_message.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatbotMessage message;

  const ChatMessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUser = message.isUser;
    final userBg = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;
    final userFg = isDark ? const Color(0xFF082033) : Colors.white;
    final assistantBg = isDark ? AppColors.darkSurface : AppColors.surface;
    final assistantFg = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final align = isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isUser ? 18 : 6),
      bottomRight: Radius.circular(isUser ? 6 : 18),
    );

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.76,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isUser ? userBg : assistantBg,
        borderRadius: radius,
        border: isUser ? null : Border.all(color: border),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: message.isPending
          ? _TypingIndicator(color: assistantFg.withValues(alpha: 0.65))
          : message.isUser || message.isError
          ? Text(
              message.content,
              style: TextStyle(
                color: message.isError
                    ? (isDark ? const Color(0xFFF87171) : AppColors.danger)
                    : (isUser ? userFg : assistantFg),
                fontSize: 14.5,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            )
          : MarkdownBody(
              data: message.content,
              selectable: true,
              styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                  .copyWith(
                    p: TextStyle(
                      color: assistantFg,
                      fontSize: 14.5,
                      height: 1.5,
                    ),
                    strong: TextStyle(
                      color: assistantFg,
                      fontWeight: FontWeight.w700,
                    ),
                    em: TextStyle(
                      color: assistantFg,
                      fontStyle: FontStyle.italic,
                    ),
                    listBullet: TextStyle(
                      color: assistantFg,
                      fontSize: 14.5,
                      height: 1.5,
                    ),
                    h1: TextStyle(
                      color: assistantFg,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                    h2: TextStyle(
                      color: assistantFg,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    h3: TextStyle(
                      color: assistantFg,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    blockquote: TextStyle(
                      color: assistantFg.withValues(alpha: 0.85),
                      fontSize: 14.5,
                      height: 1.5,
                    ),
                    code: TextStyle(
                      color: assistantFg,
                      backgroundColor: isDark
                          ? AppColors.darkFieldFill
                          : AppColors.fieldFill,
                      fontSize: 13.5,
                    ),
                    codeblockDecoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkFieldFill
                          : AppColors.fieldFill,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
            ),
    );

    final time = _formatTime(message.createdAt);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[
                _AssistantAvatar(isDark: isDark),
                const SizedBox(width: 8),
              ],
              Flexible(child: bubble),
              if (isUser) const SizedBox(width: 2),
            ],
          ),
          if (time != null)
            Padding(
              padding: EdgeInsets.only(
                top: 4,
                left: isUser ? 0 : 40,
                right: isUser ? 4 : 0,
              ),
              child: Text(
                time,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _formatTime(DateTime? dt) {
    if (dt == null) return null;
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _AssistantAvatar extends StatelessWidget {
  final bool isDark;
  const _AssistantAvatar({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E3A5F), const Color(0xFF183554)]
              : [AppColors.primaryContainer, const Color(0xFFE8F1FB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        size: 16,
        color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  final Color color;
  const _TypingIndicator({required this.color});

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = (_controller.value + (i * 0.2)) % 1.0;
            final scale =
                0.45 + (0.55 * (1 - (2 * (t - 0.5)).abs()).clamp(0.0, 1.0));
            final opacity = 0.35 + (0.65 * scale);
            return Container(
              margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: opacity),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
