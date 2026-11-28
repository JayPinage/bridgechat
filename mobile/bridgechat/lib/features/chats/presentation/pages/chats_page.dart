import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/network/websocket_service.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../bloc/chat_list_bloc.dart';
import '../bloc/chat_list_event.dart';
import '../bloc/chat_list_state.dart';
import '../widgets/chat_tile.dart';

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      context.read<ChatListBloc>().add(
        ChatListLoadRequested(currentUserId: authState.user.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final authState = context.watch<AuthBloc>().state;
    final currentUserId = authState is AuthAuthenticated
        ? authState.user.id
        : '';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'BridgeChat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          StreamBuilder<WsConnectionState>(
            stream: sl<WebSocketService>().connectionState,
            initialData: sl<WebSocketService>().currentState,
            builder: (context, snapshot) {
              final wsState = snapshot.data ?? WsConnectionState.disconnected;
              if (wsState == WsConnectionState.connected) {
                return const SizedBox.shrink();
              }
              final isConnecting = wsState == WsConnectionState.connecting;
              return Container(
                width: double.infinity,
                color: isConnecting
                    ? colorScheme.secondaryContainer
                    : colorScheme.errorContainer,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isConnecting)
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        Icons.cloud_off_outlined,
                        size: 16,
                        color: colorScheme.onErrorContainer,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      isConnecting
                          ? 'Connecting to real-time server...'
                          : 'Offline — reconnecting automatically',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: isConnecting
                            ? colorScheme.onSecondaryContainer
                            : colorScheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: BlocBuilder<ChatListBloc, ChatListState>(
              builder: (context, state) {
                if (state.status == ChatListStatus.loading &&
                    state.chats.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state.status == ChatListStatus.error &&
                    state.chats.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.wifi_off_rounded,
                            size: 48,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            state.errorMessage ?? 'Failed to load chats',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.tonal(
                            onPressed: () {
                              context.read<ChatListBloc>().add(
                                ChatListLoadRequested(
                                  currentUserId: currentUserId,
                                ),
                              );
                            },
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (state.chats.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 64,
                            color: colorScheme.primary.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No conversations yet',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap the button below to search for someone and start chatting.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    context.read<ChatListBloc>().add(
                      const ChatListRefreshRequested(),
                    );
                  },
                  child: ListView.separated(
                    itemCount: state.chats.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 82),
                    itemBuilder: (context, index) {
                      final chat = state.chats[index];
                      return ChatTile(
                        chat: chat,
                        currentUserId: currentUserId,
                        onTap: () =>
                            context.push('/chats/${chat.id}', extra: chat),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/search'),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New Chat'),
      ),
    );
  }
}
