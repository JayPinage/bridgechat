import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/chat_entity.dart';

class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.chat,
    required this.currentUserId,
    required this.onTap,
  });

  final ChatEntity chat;
  final String currentUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final other = chat.otherParticipant(currentUserId);
    final displayName = other?.displayName ?? 'Unknown User';
    final initials = displayName.isNotEmpty
        ? displayName[0].toUpperCase()
        : '?';
    final lastMessage = chat.lastMessage;
    final isOwnLastMessage = lastMessage?.senderId == currentUserId;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: colorScheme.primaryContainer,
            child: Text(
              initials,
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (other?.isOnline == true)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E),
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.surface, width: 2.2),
                ),
              ),
            ),
        ],
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: chat.unreadCount > 0
                    ? FontWeight.w700
                    : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormatter.chatListTime(
              lastMessage?.createdAt ?? chat.updatedAt,
            ),
            style: textTheme.bodySmall?.copyWith(
              color: chat.unreadCount > 0
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              fontWeight: chat.unreadCount > 0
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            if (isOwnLastMessage && lastMessage != null) ...[
              _StatusTick(status: lastMessage.status),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                lastMessage?.content ?? 'Say hello!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: chat.unreadCount > 0
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                  fontWeight: chat.unreadCount > 0
                      ? FontWeight.w500
                      : FontWeight.normal,
                ),
              ),
            ),
            if (chat.unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  chat.unreadCount > 99 ? '99+' : '${chat.unreadCount}',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusTick extends StatelessWidget {
  const _StatusTick({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (status == 'read') {
      return const Icon(Icons.done_all, size: 16, color: Color(0xFF3B82F6));
    }
    if (status == 'delivered') {
      return Icon(
        Icons.done_all,
        size: 16,
        color: colorScheme.onSurfaceVariant,
      );
    }
    return Icon(Icons.check, size: 16, color: colorScheme.onSurfaceVariant);
  }
}
