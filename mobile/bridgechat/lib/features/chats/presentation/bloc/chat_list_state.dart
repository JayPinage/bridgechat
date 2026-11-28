import 'package:equatable/equatable.dart';

import '../../domain/entities/chat_entity.dart';

enum ChatListStatus { initial, loading, loaded, error }

class ChatListState extends Equatable {
  const ChatListState({
    this.status = ChatListStatus.initial,
    this.chats = const [],
    this.errorMessage,
    this.activeChatId,
  });

  final ChatListStatus status;
  final List<ChatEntity> chats;
  final String? errorMessage;
  final String? activeChatId;

  ChatListState copyWith({
    ChatListStatus? status,
    List<ChatEntity>? chats,
    String? errorMessage,
    String? activeChatId,
    bool clearActiveChat = false,
  }) {
    return ChatListState(
      status: status ?? this.status,
      chats: chats ?? this.chats,
      errorMessage: errorMessage,
      activeChatId: clearActiveChat
          ? null
          : (activeChatId ?? this.activeChatId),
    );
  }

  @override
  List<Object?> get props => [status, chats, errorMessage, activeChatId];
}
