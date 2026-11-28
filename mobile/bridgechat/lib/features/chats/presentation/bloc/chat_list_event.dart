import 'package:equatable/equatable.dart';

import '../../domain/entities/chat_entity.dart';

sealed class ChatListEvent extends Equatable {
  const ChatListEvent();

  @override
  List<Object?> get props => [];
}

final class ChatListLoadRequested extends ChatListEvent {
  const ChatListLoadRequested({required this.currentUserId});

  final String currentUserId;

  @override
  List<Object?> get props => [currentUserId];
}

final class ChatListRefreshRequested extends ChatListEvent {
  const ChatListRefreshRequested();
}

final class ChatListChatCreated extends ChatListEvent {
  const ChatListChatCreated(this.chat);

  final ChatEntity chat;

  @override
  List<Object?> get props => [chat];
}

final class ChatListActiveChatChanged extends ChatListEvent {
  const ChatListActiveChatChanged(this.chatId);

  final String? chatId;

  @override
  List<Object?> get props => [chatId];
}

final class ChatListWsEventReceived extends ChatListEvent {
  const ChatListWsEventReceived(this.event);

  final Map<String, dynamic> event;

  @override
  List<Object?> get props => [event];
}
