import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/message_model.dart';

class MessageRepository {
  MessageRepository(this._dioClient);

  final DioClient _dioClient;

  Future<PaginatedMessagesModel> getMessages(
    String chatId, {
    String? before,
    int limit = 30,
  }) async {
    final response = await _dioClient.dio.get<Map<String, dynamic>>(
      '/chats/$chatId/messages',
      queryParameters: {'before': ?before, 'limit': limit},
    );
    return PaginatedMessagesModel.fromJson(response.data!);
  }

  Future<MessageModel> sendMessageRest({
    required String chatId,
    required String content,
    String messageType = 'text',
    String? mediaUrl,
    String? tempId,
  }) async {
    final response = await _dioClient.dio.post<Map<String, dynamic>>(
      '/chats/$chatId/messages',
      data: {
        'content': content,
        'message_type': messageType,
        'media_url': ?mediaUrl,
        'temp_id': ?tempId,
      },
    );
    return MessageModel.fromJson(response.data!);
  }

  Future<String> uploadImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    final safeName = filename.isNotEmpty ? filename : 'image.jpg';
    final mediaType = _imageMediaType(safeName);
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: safeName,
        contentType: mediaType,
      ),
    });
    final response = await _dioClient.dio.post<Map<String, dynamic>>(
      '/uploads/image',
      data: formData,
    );
    return response.data!['url'] as String;
  }

  DioMediaType _imageMediaType(String filePath) {
    final lower = filePath.toLowerCase();
    if (lower.endsWith('.png')) return DioMediaType('image', 'png');
    if (lower.endsWith('.webp')) return DioMediaType('image', 'webp');
    if (lower.endsWith('.gif')) return DioMediaType('image', 'gif');
    return DioMediaType('image', 'jpeg');
  }

  Future<void> markReadRest(String chatId) async {
    await _dioClient.dio.post<void>('/chats/$chatId/read');
  }
}
