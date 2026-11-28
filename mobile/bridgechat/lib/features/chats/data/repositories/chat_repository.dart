import '../../../../core/network/dio_client.dart';
import '../models/chat_model.dart';

class ChatRepository {
  ChatRepository(this._dioClient);

  final DioClient _dioClient;

  Future<List<ChatModel>> getChats() async {
    final response = await _dioClient.dio.get<List<dynamic>>('/chats');
    final list = response.data ?? <dynamic>[];
    return list
        .map((item) => ChatModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ChatModel> createOrGetChat(String participantId) async {
    final response = await _dioClient.dio.post<Map<String, dynamic>>(
      '/chats',
      data: {'participant_id': participantId},
    );
    return ChatModel.fromJson(response.data!);
  }
}
