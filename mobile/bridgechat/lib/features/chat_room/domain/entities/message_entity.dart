import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum MessageType { text, image }

enum MessageDeliveryStatus { pending, sent, delivered, read, failed }

class MessageEntity extends Equatable {
  const MessageEntity({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.content,
    required this.createdAt,
    this.messageType = MessageType.text,
    this.mediaUrl,
    this.localImagePath,
    this.localImageBytes,
    this.localFileName,
    this.status = MessageDeliveryStatus.sent,
    this.tempId,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String content;
  final MessageType messageType;
  final String? mediaUrl;
  final String? localImagePath;
  final Uint8List? localImageBytes;
  final String? localFileName;
  final MessageDeliveryStatus status;
  final String? tempId;
  final DateTime createdAt;

  MessageEntity copyWith({
    String? id,
    String? mediaUrl,
    String? localImagePath,
    Uint8List? localImageBytes,
    String? localFileName,
    MessageDeliveryStatus? status,
  }) {
    return MessageEntity(
      id: id ?? this.id,
      chatId: chatId,
      senderId: senderId,
      content: content,
      messageType: messageType,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      localImagePath: localImagePath ?? this.localImagePath,
      localImageBytes: localImageBytes ?? this.localImageBytes,
      localFileName: localFileName ?? this.localFileName,
      status: status ?? this.status,
      tempId: tempId,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    chatId,
    senderId,
    content,
    messageType,
    mediaUrl,
    localImagePath,
    localImageBytes,
    localFileName,
    status,
    tempId,
    createdAt,
  ];
}
