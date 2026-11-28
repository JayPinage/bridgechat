import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/user_entity.dart';

class LastMessageEntity extends Equatable {
  const LastMessageEntity({
    required this.id,
    required this.senderId,
    required this.content,
    required this.messageType,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String content;
  final String messageType;
  final String status;
  final DateTime createdAt;

  LastMessageEntity copyWith({String? status}) {
    return LastMessageEntity(
      id: id,
      senderId: senderId,
      content: content,
      messageType: messageType,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    senderId,
    content,
    messageType,
    status,
    createdAt,
  ];
}

class ChatEntity extends Equatable {
  const ChatEntity({
    required this.id,
    required this.participants,
    required this.createdAt,
    required this.updatedAt,
    this.lastMessage,
    this.unreadCount = 0,
  });

  final String id;
  final List<UserEntity> participants;
  final LastMessageEntity? lastMessage;
  final int unreadCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserEntity? otherParticipant(String currentUserId) {
    for (final p in participants) {
      if (p.id != currentUserId) return p;
    }
    return participants.isNotEmpty ? participants.first : null;
  }

  ChatEntity copyWith({
    List<UserEntity>? participants,
    LastMessageEntity? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
  }) {
    return ChatEntity(
      id: id,
      participants: participants ?? this.participants,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    participants,
    lastMessage,
    unreadCount,
    createdAt,
    updatedAt,
  ];
}
