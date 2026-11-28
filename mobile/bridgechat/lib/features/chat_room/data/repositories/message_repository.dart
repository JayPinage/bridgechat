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

  Future<String> uploadImage(String filePath) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final response = await _dioClient.dio.post<Map<String, dynamic>>(
      '/uploads/image',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return response.data!['url'] as String;
  }

  Future<void> markReadRest(String chatId) async {
    await _dioClient.dio.post<void>('/chats/$chatId/read');
  }
}
