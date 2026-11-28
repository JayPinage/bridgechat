import '../../../auth/data/models/user_model.dart';
import '../../domain/entities/chat_entity.dart';

class LastMessageModel extends LastMessageEntity {
  const LastMessageModel({
    required super.id,
    required super.senderId,
    required super.content,
    required super.messageType,
    required super.status,
    required super.createdAt,
  });

  factory LastMessageModel.fromJson(Map<String, dynamic> json) {
    return LastMessageModel(
      id: json['id'] as String,
      senderId: json['sender_id'] as String,
      content: (json['content'] as String?) ?? '',
      messageType: (json['message_type'] as String?) ?? 'text',
      status: (json['status'] as String?) ?? 'sent',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class ChatModel extends ChatEntity {
  const ChatModel({
    required super.id,
    required super.participants,
    required super.createdAt,
    required super.updatedAt,
    super.lastMessage,
    super.unreadCount,
  });

  factory ChatModel.fromJson(Map<String, dynamic> json) {
    final rawParticipants = json['participants'] as List<dynamic>? ?? [];
    final participants = rawParticipants
        .map((p) => UserModel.fromJson(p as Map<String, dynamic>))
        .toList();

    return ChatModel(
      id: json['id'] as String,
      participants: participants,
      lastMessage: json['last_message'] != null
          ? LastMessageModel.fromJson(
              json['last_message'] as Map<String, dynamic>,
            )
          : null,
      unreadCount: (json['unread_count'] as int?) ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
