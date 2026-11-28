import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/entities/message_entity.dart';

enum ChatRoomStatus { initial, loading, loaded, error }

class ChatRoomState extends Equatable {
  const ChatRoomState({
    this.status = ChatRoomStatus.initial,
    this.messages = const [],
    this.hasMore = false,
    this.nextCursor,
    this.isLoadingMore = false,
    this.isOtherTyping = false,
    this.otherUser,
    this.errorMessage,
  });

  final ChatRoomStatus status;
  final List<MessageEntity> messages;
  final bool hasMore;
  final String? nextCursor;
  final bool isLoadingMore;
  final bool isOtherTyping;
  final UserEntity? otherUser;
  final String? errorMessage;

  ChatRoomState copyWith({
    ChatRoomStatus? status,
    List<MessageEntity>? messages,
    bool? hasMore,
    String? nextCursor,
    bool clearCursor = false,
    bool? isLoadingMore,
    bool? isOtherTyping,
    UserEntity? otherUser,
    String? errorMessage,
  }) {
    return ChatRoomState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isOtherTyping: isOtherTyping ?? this.isOtherTyping,
      otherUser: otherUser ?? this.otherUser,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    messages,
    hasMore,
    nextCursor,
    isLoadingMore,
    isOtherTyping,
    otherUser,
    errorMessage,
  ];
}
