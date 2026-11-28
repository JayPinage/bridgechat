import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/websocket_service.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../data/repositories/chat_repository.dart';
import '../../domain/entities/chat_entity.dart';
import 'chat_list_event.dart';
import 'chat_list_state.dart';

class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  ChatListBloc({required this.chatRepository, required this.webSocketService})
    : super(const ChatListState()) {
    on<ChatListLoadRequested>(_onLoadRequested);
    on<ChatListRefreshRequested>(_onRefreshRequested);
    on<ChatListChatCreated>(_onChatCreated);
    on<ChatListActiveChatChanged>(_onActiveChatChanged);
    on<ChatListWsEventReceived>(_onWsEventReceived);

    _wsSubscription = webSocketService.events.listen((event) {
      add(ChatListWsEventReceived(event));
    });
  }

  final ChatRepository chatRepository;
  final WebSocketService webSocketService;
  StreamSubscription<Map<String, dynamic>>? _wsSubscription;
  String? _currentUserId;

  Future<void> _onLoadRequested(
    ChatListLoadRequested event,
    Emitter<ChatListState> emit,
  ) async {
    _currentUserId = event.currentUserId;
    emit(state.copyWith(status: ChatListStatus.loading));
    await _fetchChats(emit);
  }

  Future<void> _onRefreshRequested(
    ChatListRefreshRequested event,
    Emitter<ChatListState> emit,
  ) async {
    await _fetchChats(emit);
  }

  Future<void> _fetchChats(Emitter<ChatListState> emit) async {
    try {
      final chats = await chatRepository.getChats();
      emit(state.copyWith(status: ChatListStatus.loaded, chats: chats));
    } catch (e) {
      emit(
        state.copyWith(
          status: ChatListStatus.error,
          errorMessage: DioClient.extractErrorMessage(e),
        ),
      );
    }
  }

  void _onChatCreated(ChatListChatCreated event, Emitter<ChatListState> emit) {
    final exists = state.chats.any((c) => c.id == event.chat.id);
    if (exists) return;
    final updated = [event.chat, ...state.chats];
    emit(state.copyWith(status: ChatListStatus.loaded, chats: updated));
  }

  void _onActiveChatChanged(
    ChatListActiveChatChanged event,
    Emitter<ChatListState> emit,
  ) {
    if (event.chatId == null) {
      emit(state.copyWith(clearActiveChat: true));
      return;
    }
    final updated = state.chats.map((chat) {
      if (chat.id == event.chatId && chat.unreadCount > 0) {
        return chat.copyWith(unreadCount: 0);
      }
      return chat;
    }).toList();
    emit(state.copyWith(activeChatId: event.chatId, chats: updated));
  }

  Future<void> _onWsEventReceived(
    ChatListWsEventReceived event,
    Emitter<ChatListState> emit,
  ) async {
    final data = event.event;
    final type = data['type'] as String?;

    if (type == 'new_message') {
      final msg = data['message'] as Map<String, dynamic>?;
      if (msg == null) return;
      final chatId = msg['chat_id'] as String;
      final senderId = msg['sender_id'] as String;
      final msgType = (msg['message_type'] as String?) ?? 'text';
      final content = msgType == 'image'
          ? '📷 Photo'
          : ((msg['content'] as String?) ?? '');
      final createdAt = DateTime.parse(msg['created_at'] as String);

      final idx = state.chats.indexWhere((c) => c.id == chatId);
      if (idx == -1) {
        await _fetchChats(emit);
        return;
      }

      final target = state.chats[idx];
      final shouldIncrementUnread =
          senderId != _currentUserId && state.activeChatId != chatId;

      final updatedChat = target.copyWith(
        lastMessage: LastMessageEntity(
          id: msg['id'] as String,
          senderId: senderId,
          content: content,
          messageType: msgType,
          status: (msg['status'] as String?) ?? 'sent',
          createdAt: createdAt,
        ),
        unreadCount: shouldIncrementUnread
            ? target.unreadCount + 1
            : target.unreadCount,
        updatedAt: createdAt,
      );

      final reordered = [...state.chats]
        ..removeAt(idx)
        ..insert(0, updatedChat);
      emit(state.copyWith(chats: reordered));
    } else if (type == 'presence') {
      final userId = data['user_id'] as String?;
      final isOnline = (data['is_online'] as bool?) ?? false;
      final lastSeen = data['last_seen'] != null
          ? DateTime.tryParse(data['last_seen'] as String)
          : null;
      if (userId == null) return;

      final updatedChats = state.chats.map((chat) {
        final hasUser = chat.participants.any((p) => p.id == userId);
        if (!hasUser) return chat;
        final updatedParticipants = chat.participants.map((p) {
          if (p.id != userId) return p;
          return UserEntity(
            id: p.id,
            email: p.email,
            username: p.username,
            displayName: p.displayName,
            avatarUrl: p.avatarUrl,
            isOnline: isOnline,
            lastSeen: lastSeen ?? p.lastSeen,
            createdAt: p.createdAt,
          );
        }).toList();
        return chat.copyWith(participants: updatedParticipants);
      }).toList();

      emit(state.copyWith(chats: updatedChats));
    } else if (type == 'message_read') {
      final chatId = data['chat_id'] as String?;
      final readerId = data['reader_id'] as String?;
      if (chatId == null) return;

      final updatedChats = state.chats.map((chat) {
        if (chat.id != chatId) return chat;
        var next = chat;
        if (readerId == _currentUserId) {
          next = next.copyWith(unreadCount: 0);
        }
        if (next.lastMessage != null &&
            next.lastMessage!.senderId != readerId) {
          next = next.copyWith(
            lastMessage: next.lastMessage!.copyWith(status: 'read'),
          );
        }
        return next;
      }).toList();

      emit(state.copyWith(chats: updatedChats));
    }
  }

  @override
  Future<void> close() {
    _wsSubscription?.cancel();
    return super.close();
  }
}
