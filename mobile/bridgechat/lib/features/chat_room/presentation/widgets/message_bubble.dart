import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/message_entity.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.onRetry,
  });

  final MessageEntity message;
  final bool isMe;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final bubbleColor = isMe
        ? colorScheme.primary
        : colorScheme.surfaceContainerHighest;
    final textColor = isMe ? colorScheme.onPrimary : colorScheme.onSurface;
    final metaColor = isMe
        ? colorScheme.onPrimary.withValues(alpha: 0.75)
        : colorScheme.onSurfaceVariant;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.76,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          padding: message.messageType == MessageType.image
              ? const EdgeInsets.all(6)
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMe ? 18 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.messageType == MessageType.image)
                _ImageContent(message: message)
              else
                Text(
                  message.content,
                  style: textTheme.bodyMedium?.copyWith(color: textColor),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormatter.messageTime(message.createdAt),
                    style: textTheme.labelSmall?.copyWith(
                      color: metaColor,
                      fontSize: 11,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    _DeliveryIcon(
                      status: message.status,
                      color: metaColor,
                      onRetry: onRetry,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageContent extends StatelessWidget {
  const _ImageContent({required this.message});

  final MessageEntity message;

  @override
  Widget build(BuildContext context) {
    final isUploading = message.status == MessageDeliveryStatus.pending;
    Widget imageWidget;

    if (message.localImagePath != null &&
        File(message.localImagePath!).existsSync()) {
      imageWidget = Image.file(
        File(message.localImagePath!),
        width: 220,
        height: 220,
        fit: BoxFit.cover,
      );
    } else if (message.mediaUrl != null) {
      imageWidget = CachedNetworkImage(
        imageUrl: AppConfig.resolveMediaUrl(message.mediaUrl!),
        width: 220,
        height: 220,
        fit: BoxFit.cover,
        placeholder: (_, _) => const SizedBox(
          width: 220,
          height: 220,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
        errorWidget: (_, _, _) => const SizedBox(
          width: 220,
          height: 140,
          child: Center(child: Icon(Icons.broken_image_outlined, size: 36)),
        ),
      );
    } else {
      imageWidget = const SizedBox(
        width: 220,
        height: 140,
        child: Center(child: Icon(Icons.image_not_supported_outlined)),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          imageWidget,
          if (isUploading)
            Container(
              width: 220,
              height: 220,
              color: Colors.black38,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeliveryIcon extends StatelessWidget {
  const _DeliveryIcon({
    required this.status,
    required this.color,
    this.onRetry,
  });

  final MessageDeliveryStatus status;
  final Color color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      MessageDeliveryStatus.pending => Icon(
        Icons.access_time_rounded,
        size: 14,
        color: color,
      ),
      MessageDeliveryStatus.sent => Icon(Icons.check, size: 15, color: color),
      MessageDeliveryStatus.delivered => Icon(
        Icons.done_all,
        size: 15,
        color: color,
      ),
      MessageDeliveryStatus.read => const Icon(
        Icons.done_all,
        size: 15,
        color: Color(0xFF93C5FD),
      ),
      MessageDeliveryStatus.failed => GestureDetector(
        onTap: onRetry,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 15,
              color: Theme.of(context).colorScheme.errorContainer,
            ),
            const SizedBox(width: 2),
            Text(
              'Retry',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.errorContainer,
              ),
            ),
          ],
        ),
      ),
    };
  }
}
