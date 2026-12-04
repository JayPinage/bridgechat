import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/websocket_service.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../data/models/message_model.dart';
import '../../data/repositories/message_repository.dart';
import '../../domain/entities/message_entity.dart';
import 'chat_room_event.dart';
import 'chat_room_state.dart';

class ChatRoomBloc extends Bloc<ChatRoomEvent, ChatRoomState> {
  ChatRoomBloc({
    required this.messageRepository,
    required this.webSocketService,
  }) : super(const ChatRoomState()) {
    on<ChatRoomOpened>(_onOpened);
    on<ChatRoomLoadMoreRequested>(_onLoadMore);
    on<ChatRoomMessageSent>(_onMessageSent);
    on<ChatRoomImageSent>(_onImageSent);
    on<ChatRoomRetryMessageRequested>(_onRetryMessage);
    on<ChatRoomTextChanged>(_onTextChanged);
    on<ChatRoomWsEventReceived>(_onWsEventReceived);

    _wsSubscription = webSocketService.events.listen((event) {
      add(ChatRoomWsEventReceived(event));
    });
  }

  final MessageRepository messageRepository;
  final WebSocketService webSocketService;
  final _uuid = const Uuid();

  StreamSubscription<Map<String, dynamic>>? _wsSubscription;
  Timer? _typingStopTimer;
  bool _isTyping = false;
  late String _chatId;
  late String _currentUserId;

  Future<void> _onOpened(
    ChatRoomOpened event,
    Emitter<ChatRoomState> emit,
  ) async {
    _chatId = event.chatId;
    _currentUserId = event.currentUserId;
    emit(
      state.copyWith(
        status: ChatRoomStatus.loading,
        otherUser: event.otherUser,
      ),
    );

    try {
      final page = await messageRepository.getMessages(_chatId);
      emit(
        state.copyWith(
          status: ChatRoomStatus.loaded,
          messages: page.items,
          hasMore: page.hasMore,
          nextCursor: page.nextCursor,
        ),
      );
      _sendMarkRead();
    } catch (e) {
      emit(
        state.copyWith(
          status: ChatRoomStatus.error,
          errorMessage: DioClient.extractErrorMessage(e),
        ),
      );
    }
  }

  Future<void> _onLoadMore(
    ChatRoomLoadMoreRequested event,
    Emitter<ChatRoomState> emit,
  ) async {
    if (!state.hasMore || state.isLoadingMore || state.nextCursor == null) {
      return;
    }

    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await messageRepository.getMessages(
        _chatId,
        before: state.nextCursor,
      );
      emit(
        state.copyWith(
          messages: [...state.messages, ...page.items],
          hasMore: page.hasMore,
          nextCursor: page.nextCursor,
          clearCursor: page.nextCursor == null,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onMessageSent(
    ChatRoomMessageSent event,
    Emitter<ChatRoomState> emit,
  ) async {
    final trimmed = event.content.trim();
    if (trimmed.isEmpty) return;

    _stopTypingNow();

    final tempId = _uuid.v4();
    final optimistic = MessageEntity(
      id: tempId,
      chatId: _chatId,
      senderId: _currentUserId,
      content: trimmed,
      messageType: MessageType.text,
      status: MessageDeliveryStatus.pending,
      tempId: tempId,
      createdAt: DateTime.now().toUtc(),
    );

    emit(state.copyWith(messages: [optimistic, ...state.messages]));
    await _dispatchMessage(optimistic, emit);
  }

  Future<void> _onImageSent(
    ChatRoomImageSent event,
    Emitter<ChatRoomState> emit,
  ) async {
    final tempId = _uuid.v4();
    final optimistic = MessageEntity(
      id: tempId,
      chatId: _chatId,
      senderId: _currentUserId,
      content: '',
      messageType: MessageType.image,
      localImagePath: event.filePath,
      localImageBytes: event.bytes,
      localFileName: event.fileName,
      status: MessageDeliveryStatus.pending,
      tempId: tempId,
      createdAt: DateTime.now().toUtc(),
    );

    emit(state.copyWith(messages: [optimistic, ...state.messages]));
    await _uploadAndSendImage(optimistic, emit);
  }

  Future<void> _onRetryMessage(
    ChatRoomRetryMessageRequested event,
    Emitter<ChatRoomState> emit,
  ) async {
    final idx = state.messages.indexWhere(
      (m) => m.tempId == event.tempId || m.id == event.tempId,
    );
    if (idx == -1) return;

    final target = state.messages[idx].copyWith(
      status: MessageDeliveryStatus.pending,
    );
    final updated = [...state.messages]..[idx] = target;
    emit(state.copyWith(messages: updated));

    if (target.messageType == MessageType.image &&
        target.mediaUrl == null &&
        target.localImageBytes != null) {
      await _uploadAndSendImage(target, emit);
    } else {
      await _dispatchMessage(target, emit);
    }
  }

  Future<void> _uploadAndSendImage(
    MessageEntity optimistic,
    Emitter<ChatRoomState> emit,
  ) async {
    try {
      final mediaUrl = await messageRepository.uploadImage(
        bytes: optimistic.localImageBytes!,
        filename: optimistic.localFileName ?? 'image.jpg',
      );
      final withMedia = optimistic.copyWith(mediaUrl: mediaUrl);
      _replaceMessage(optimistic.id, withMedia, emit);
      await _dispatchMessage(withMedia, emit);
    } catch (_) {
      _replaceMessage(
        optimistic.id,
        optimistic.copyWith(status: MessageDeliveryStatus.failed),
        emit,
      );
    }
  }

  Future<void> _dispatchMessage(
    MessageEntity msg,
    Emitter<ChatRoomState> emit,
  ) async {
    if (webSocketService.currentState == WsConnectionState.connected) {
      webSocketService.sendEvent({
        'type': 'send_message',
        'chat_id': _chatId,
        'content': msg.content,
        'message_type': msg.messageType == MessageType.image ? 'image' : 'text',
        if (msg.mediaUrl != null) 'media_url': msg.mediaUrl,
        'temp_id': msg.tempId ?? msg.id,
      });
      return;
    }

    // Fallback to REST if socket is temporarily disconnected
    try {
      final saved = await messageRepository.sendMessageRest(
        chatId: _chatId,
        content: msg.content,
        messageType: msg.messageType == MessageType.image ? 'image' : 'text',
        mediaUrl: msg.mediaUrl,
        tempId: msg.tempId ?? msg.id,
      );
      _replaceMessage(msg.id, saved, emit);
    } catch (_) {
      _replaceMessage(
        msg.id,
        msg.copyWith(status: MessageDeliveryStatus.failed),
        emit,
      );
    }
  }

  void _onTextChanged(ChatRoomTextChanged event, Emitter<ChatRoomState> emit) {
    final hasText = event.text.trim().isNotEmpty;
    if (hasText && !_isTyping) {
      _isTyping = true;
      webSocketService.sendEvent({'type': 'typing_start', 'chat_id': _chatId});
    }

    _typingStopTimer?.cancel();
    if (hasText) {
      _typingStopTimer = Timer(const Duration(seconds: 2), _stopTypingNow);
    } else {
      _stopTypingNow();
    }
  }

  void _stopTypingNow() {
    _typingStopTimer?.cancel();
    if (_isTyping) {
      _isTyping = false;
      webSocketService.sendEvent({'type': 'typing_stop', 'chat_id': _chatId});
    }
  }

  void _sendMarkRead() {
    if (webSocketService.currentState == WsConnectionState.connected) {
      webSocketService.sendEvent({'type': 'mark_read', 'chat_id': _chatId});
    } else {
      messageRepository.markReadRest(_chatId).catchError((_) {});
    }
  }

  void _onWsEventReceived(
    ChatRoomWsEventReceived event,
    Emitter<ChatRoomState> emit,
  ) {
    final data = event.event;
    final type = data['type'] as String?;

    if (type == 'new_message') {
      final raw = data['message'] as Map<String, dynamic>?;
      if (raw == null) return;
      final incoming = MessageModel.fromJson(raw);
      if (incoming.chatId != _chatId) return;

      final existingIdx = state.messages.indexWhere(
        (m) =>
            m.id == incoming.id ||
            (incoming.tempId != null &&
                (m.tempId == incoming.tempId || m.id == incoming.tempId)),
      );

      final updated = [...state.messages];
      if (existingIdx != -1) {
        updated[existingIdx] = incoming;
      } else {
        updated.insert(0, incoming);
      }

      emit(state.copyWith(messages: updated, isOtherTyping: false));
      if (incoming.senderId != _currentUserId) {
        _sendMarkRead();
      }
    } else if (type == 'typing') {
      if (data['chat_id'] != _chatId) return;
      if (data['user_id'] == _currentUserId) return;
      final isTyping = (data['is_typing'] as bool?) ?? false;
      emit(state.copyWith(isOtherTyping: isTyping));
    } else if (type == 'message_read') {
      if (data['chat_id'] != _chatId) return;
      final ids = (data['message_ids'] as List<dynamic>? ?? [])
          .cast<String>()
          .toSet();
      if (ids.isEmpty) return;

      final updated = state.messages.map((m) {
        if (ids.contains(m.id)) {
          return m.copyWith(status: MessageDeliveryStatus.read);
        }
        return m;
      }).toList();
      emit(state.copyWith(messages: updated));
    } else if (type == 'presence') {
      final other = state.otherUser;
      if (other == null || data['user_id'] != other.id) return;
      final isOnline = (data['is_online'] as bool?) ?? false;
      final lastSeen = data['last_seen'] != null
          ? DateTime.tryParse(data['last_seen'] as String)
          : null;
      emit(
        state.copyWith(
          otherUser: UserEntity(
            id: other.id,
            email: other.email,
            username: other.username,
            displayName: other.displayName,
            avatarUrl: other.avatarUrl,
            isOnline: isOnline,
            lastSeen: lastSeen ?? other.lastSeen,
            createdAt: other.createdAt,
          ),
        ),
      );
    } else if (type == 'error') {
      final tempId = data['temp_id'] as String?;
      if (tempId != null) {
        _replaceMessage(
          tempId,
          state.messages
              .firstWhere(
                (m) => m.tempId == tempId || m.id == tempId,
                orElse: () => MessageEntity(
                  id: tempId,
                  chatId: _chatId,
                  senderId: _currentUserId,
                  content: '',
                  createdAt: DateTime.now(),
                ),
              )
              .copyWith(status: MessageDeliveryStatus.failed),
          emit,
        );
      }
    }
  }

  void _replaceMessage(
    String targetId,
    MessageEntity replacement,
    Emitter<ChatRoomState> emit,
  ) {
    final idx = state.messages.indexWhere(
      (m) => m.id == targetId || m.tempId == targetId,
    );
    if (idx == -1) return;
    final updated = [...state.messages]..[idx] = replacement;
    emit(state.copyWith(messages: updated));
  }

  @override
  Future<void> close() {
    _stopTypingNow();
    _typingStopTimer?.cancel();
    _wsSubscription?.cancel();
    return super.close();
  }
}
