import '../../domain/entities/message_entity.dart';

class MessageModel extends MessageEntity {
  const MessageModel({
    required super.id,
    required super.chatId,
    required super.senderId,
    required super.content,
    required super.createdAt,
    super.messageType,
    super.mediaUrl,
    super.localImagePath,
    super.status,
    super.tempId,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawType = (json['message_type'] as String?) ?? 'text';
    final rawStatus = (json['status'] as String?) ?? 'sent';

    return MessageModel(
      id: json['id'] as String,
      chatId: json['chat_id'] as String,
      senderId: json['sender_id'] as String,
      content: (json['content'] as String?) ?? '',
      messageType: rawType == 'image' ? MessageType.image : MessageType.text,
      mediaUrl: json['media_url'] as String?,
      status: _parseStatus(rawStatus),
      tempId: json['temp_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  static MessageDeliveryStatus _parseStatus(String status) {
    return switch (status) {
      'delivered' => MessageDeliveryStatus.delivered,
      'read' => MessageDeliveryStatus.read,
      'pending' => MessageDeliveryStatus.pending,
      'failed' => MessageDeliveryStatus.failed,
      _ => MessageDeliveryStatus.sent,
    };
  }
}

class PaginatedMessagesModel {
  const PaginatedMessagesModel({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<MessageModel> items;
  final String? nextCursor;
  final bool hasMore;

  factory PaginatedMessagesModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? [];
    return PaginatedMessagesModel(
      items: rawItems
          .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      nextCursor: json['next_cursor'] as String?,
      hasMore: (json['has_more'] as bool?) ?? false,
    );
  }
}
