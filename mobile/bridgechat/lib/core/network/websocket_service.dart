import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:web_socket_channel/web_socket_channel.dart';

import '../constants/app_config.dart';
import 'token_storage.dart';

enum WsConnectionState { disconnected, connecting, connected }

class WebSocketService {
  WebSocketService(this._tokenStorage);

  final TokenStorage _tokenStorage;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  bool _shouldReconnect = false;
  int _reconnectAttempts = 0;

  WsConnectionState _currentState = WsConnectionState.disconnected;
  WsConnectionState get currentState => _currentState;

  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  final _stateController = StreamController<WsConnectionState>.broadcast();
  Stream<WsConnectionState> get connectionState => _stateController.stream;

  Future<void> connect() async {
    if (_currentState == WsConnectionState.connecting ||
        _currentState == WsConnectionState.connected) {
      return;
    }

    _shouldReconnect = true;
    await _openSocket();
  }

  Future<void> reconnectWithNewToken() async {
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    await _closeSocket();
    if (_shouldReconnect) {
      await _openSocket();
    }
  }

  Future<void> disconnect() async {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    await _closeSocket();
    _updateState(WsConnectionState.disconnected);
  }

  void sendEvent(Map<String, dynamic> event) {
    if (_channel == null || _currentState != WsConnectionState.connected) {
      return;
    }
    try {
      _channel!.sink.add(jsonEncode(event));
    } catch (_) {
      // Socket might be closing; reconnect loop will recover.
    }
  }

  Future<void> _openSocket() async {
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      _updateState(WsConnectionState.disconnected);
      return;
    }

    _updateState(WsConnectionState.connecting);

    try {
      final uri = Uri.parse('${AppConfig.wsBaseUrl}/ws?token=$token');
      final channel = WebSocketChannel.connect(uri);
      await channel.ready;

      _channel = channel;
      _reconnectAttempts = 0;
      _updateState(WsConnectionState.connected);

      _startPingTimer();

      _subscription = channel.stream.listen(
        (raw) {
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                if (decoded['type'] == 'ping') {
                  sendEvent({'type': 'pong'});
                  return;
                }
                _eventsController.add(decoded);
              }
            } catch (_) {}
          }
        },
        onError: (_) => _handleDisconnect(),
        onDone: _handleDisconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _handleDisconnect();
    }
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    _updateState(WsConnectionState.disconnected);

    if (_shouldReconnect) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final seconds = math.min(30, math.pow(2, _reconnectAttempts).toInt());
    _reconnectAttempts++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (_shouldReconnect) {
        _openSocket();
      }
    });
  }

  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      sendEvent({'type': 'ping'});
    });
  }

  Future<void> _closeSocket() async {
    _pingTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void _updateState(WsConnectionState next) {
    _currentState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void dispose() {
    disconnect();
    _eventsController.close();
    _stateController.close();
  }
}
