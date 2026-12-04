import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/user_entity.dart';

sealed class ChatRoomEvent extends Equatable {
  const ChatRoomEvent();

  @override
  List<Object?> get props => [];
}

final class ChatRoomOpened extends ChatRoomEvent {
  const ChatRoomOpened({
    required this.chatId,
    required this.currentUserId,
    this.otherUser,
  });

  final String chatId;
  final String currentUserId;
  final UserEntity? otherUser;

  @override
  List<Object?> get props => [chatId, currentUserId, otherUser];
}

final class ChatRoomLoadMoreRequested extends ChatRoomEvent {
  const ChatRoomLoadMoreRequested();
}

final class ChatRoomMessageSent extends ChatRoomEvent {
  const ChatRoomMessageSent(this.content);

  final String content;

  @override
  List<Object?> get props => [content];
}

final class ChatRoomImageSent extends ChatRoomEvent {
  const ChatRoomImageSent({
    required this.bytes,
    required this.fileName,
    this.filePath,
  });

  final Uint8List bytes;
  final String fileName;
  final String? filePath;

  @override
  List<Object?> get props => [bytes, fileName, filePath];
}

final class ChatRoomRetryMessageRequested extends ChatRoomEvent {
  const ChatRoomRetryMessageRequested(this.tempId);

  final String tempId;

  @override
  List<Object?> get props => [tempId];
}

final class ChatRoomTextChanged extends ChatRoomEvent {
  const ChatRoomTextChanged(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

final class ChatRoomWsEventReceived extends ChatRoomEvent {
  const ChatRoomWsEventReceived(this.event);

  final Map<String, dynamic> event;

  @override
  List<Object?> get props => [event];
}
