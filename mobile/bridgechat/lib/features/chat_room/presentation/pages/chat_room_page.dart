import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../chats/domain/entities/chat_entity.dart';
import '../../../chats/presentation/bloc/chat_list_bloc.dart';
import '../../../chats/presentation/bloc/chat_list_event.dart';
import '../bloc/chat_room_bloc.dart';
import '../bloc/chat_room_event.dart';
import '../bloc/chat_room_state.dart';
import '../widgets/date_separator.dart';
import '../widgets/message_bubble.dart';

class ChatRoomPage extends StatefulWidget {
  const ChatRoomPage({super.key, required this.chatId, this.chat});

  final String chatId;
  final ChatEntity? chat;

  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _imagePicker = ImagePicker();

  late final ChatRoomBloc _roomBloc;
  late final ChatListBloc _chatListBloc;
  late final String _currentUserId;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    _currentUserId = authState is AuthAuthenticated ? authState.user.id : '';
    _chatListBloc = context.read<ChatListBloc>();
    _chatListBloc.add(ChatListActiveChatChanged(widget.chatId));

    _roomBloc = sl<ChatRoomBloc>()
      ..add(
        ChatRoomOpened(
          chatId: widget.chatId,
          currentUserId: _currentUserId,
          otherUser: widget.chat?.otherParticipant(_currentUserId),
        ),
      );

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _roomBloc.add(const ChatRoomLoadMoreRequested());
    }
  }

  void _sendText() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _roomBloc.add(ChatRoomMessageSent(text));
    _messageController.clear();
  }

  Future<void> _pickAndSendImage() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    _roomBloc.add(
      ChatRoomImageSent(
        bytes: bytes,
        fileName: picked.name,
        filePath: picked.path,
      ),
    );
  }

  @override
  void dispose() {
    _chatListBloc.add(const ChatListActiveChatChanged(null));
    _scrollController.dispose();
    _messageController.dispose();
    _roomBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocProvider.value(
      value: _roomBloc,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: BlocBuilder<ChatRoomBloc, ChatRoomState>(
            builder: (context, state) {
              final other = state.otherUser;
              final name = other?.displayName ?? 'Chat';
              final initials = name.isNotEmpty ? name[0].toUpperCase() : '?';

              String subtitleText = '';
              if (state.isOtherTyping) {
                subtitleText = 'typing...';
              } else if (other?.isOnline == true) {
                subtitleText = 'online';
              } else if (other?.lastSeen != null) {
                subtitleText = DateFormatter.lastSeen(other!.lastSeen!);
              }

              return Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: colorScheme.primaryContainer,
                    child: Text(
                      initials,
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitleText.isNotEmpty)
                          Text(
                            subtitleText,
                            style: textTheme.bodySmall?.copyWith(
                              color:
                                  state.isOtherTyping || other?.isOnline == true
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: BlocBuilder<ChatRoomBloc, ChatRoomState>(
                builder: (context, state) {
                  if (state.status == ChatRoomStatus.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.status == ChatRoomStatus.error &&
                      state.messages.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.errorMessage ?? 'Failed to load messages',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () => _roomBloc.add(
                                ChatRoomOpened(
                                  chatId: widget.chatId,
                                  currentUserId: _currentUserId,
                                  otherUser: state.otherUser,
                                ),
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (state.messages.isEmpty) {
                    return Center(
                      child: Text(
                        'No messages yet. Say hello!',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    itemCount:
                        state.messages.length + (state.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (state.isLoadingMore &&
                          index == state.messages.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }

                      final msg = state.messages[index];
                      final isLastInReversed =
                          index == state.messages.length - 1;
                      final showDateHeader =
                          isLastInReversed ||
                          !DateFormatter.isSameDay(
                            msg.createdAt,
                            state.messages[index + 1].createdAt,
                          );

                      final bubble = MessageBubble(
                        message: msg,
                        isMe: msg.senderId == _currentUserId,
                        onRetry: () => _roomBloc.add(
                          ChatRoomRetryMessageRequested(msg.tempId ?? msg.id),
                        ),
                      );

                      if (!showDateHeader) return bubble;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DateSeparator(date: msg.createdAt),
                          bubble,
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _MessageComposer(
              controller: _messageController,
              onChanged: (val) => _roomBloc.add(ChatRoomTextChanged(val)),
              onSend: _sendText,
              onAttachImage: _pickAndSendImage,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.onChanged,
    required this.onSend,
    required this.onAttachImage,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onAttachImage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Send image',
              onPressed: onAttachImage,
              icon: const Icon(Icons.image_outlined),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                maxLines: 4,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: 'Message...',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: onSend,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
