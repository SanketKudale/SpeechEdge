import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'speech_edge_chunk.dart';
import 'speech_edge_config.dart';

class SpeechEdgeClient {
  SpeechEdgeClient({
    SpeechEdgeConfig config = const SpeechEdgeConfig(),
    AudioRecorder? recorder,
  }) : _config = config,
       _recorder = recorder ?? AudioRecorder();

  final SpeechEdgeConfig _config;
  final AudioRecorder _recorder;

  final StreamController<SpeechEdgeChunk> _chunkController =
      StreamController<SpeechEdgeChunk>.broadcast();
  final StreamController<dynamic> _incomingSocketController =
      StreamController<dynamic>.broadcast();
  final ListQueue<int> _pendingBytes = ListQueue<int>();

  StreamSubscription<Uint8List>? _captureSubscription;
  StreamSubscription<dynamic>? _socketSubscription;
  WebSocketChannel? _socketChannel;

  int _sequence = 0;
  bool _isCapturing = false;

  Stream<SpeechEdgeChunk> get chunks => _chunkController.stream;
  Stream<dynamic> get incomingSocketMessages =>
      _incomingSocketController.stream;
  bool get isCapturing => _isCapturing;
  bool get isSocketConnected => _socketChannel != null;
  SpeechEdgeConfig get config => _config;

  Future<void> startCapture() async {
    if (_isCapturing) {
      return;
    }

    final hasPermission = await _recorder.hasPermission(request: true);
    if (!hasPermission) {
      throw StateError('Microphone permission not granted.');
    }

    final stream = await _recorder.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _config.sampleRate,
        numChannels: _config.channels,
        streamBufferSize: _config.streamBufferSize,
        echoCancel: _config.echoCancellation,
        noiseSuppress: _config.noiseSuppression,
        autoGain: _config.autoGainControl,
      ),
    );

    _captureSubscription = stream.listen(
      _onRawAudioBytes,
      onError: _chunkController.addError,
    );

    _isCapturing = true;
  }

  Future<void> stopCapture() async {
    if (!_isCapturing) {
      return;
    }

    await _captureSubscription?.cancel();
    _captureSubscription = null;
    await _recorder.stop();
    _isCapturing = false;

    if (_config.flushPartialChunkOnStop && _pendingBytes.isNotEmpty) {
      final bytes = Uint8List(_pendingBytes.length);
      for (var i = 0; i < bytes.length; i++) {
        bytes[i] = _pendingBytes.removeFirst();
      }
      _emitChunk(bytes);
    } else {
      _pendingBytes.clear();
    }
  }

  Future<void> connectWebSocket(Uri uri, {Iterable<String>? protocols}) async {
    await disconnectWebSocket();

    final channel = WebSocketChannel.connect(uri, protocols: protocols);
    try {
      await channel.ready;
    } catch (_) {
      await channel.sink.close();
      rethrow;
    }

    _socketSubscription = channel.stream.listen(
      _incomingSocketController.add,
      onError: _incomingSocketController.addError,
      onDone: () async {
        await disconnectWebSocket();
      },
    );

    _socketChannel = channel;
  }

  Future<void> disconnectWebSocket() async {
    final channel = _socketChannel;
    _socketChannel = null;

    await _socketSubscription?.cancel();
    _socketSubscription = null;

    await channel?.sink.close();
  }

  Future<void> dispose() async {
    await stopCapture();
    await disconnectWebSocket();
    await _recorder.dispose();
    await _chunkController.close();
    await _incomingSocketController.close();
  }

  void _onRawAudioBytes(Uint8List bytes) {
    _pendingBytes.addAll(bytes);

    while (_pendingBytes.length >= _config.chunkSizeBytes) {
      final chunkBytes = Uint8List(_config.chunkSizeBytes);
      for (var i = 0; i < chunkBytes.length; i++) {
        chunkBytes[i] = _pendingBytes.removeFirst();
      }
      _emitChunk(chunkBytes);
    }
  }

  void _emitChunk(Uint8List bytes) {
    final chunk = SpeechEdgeChunk(
      sequence: _sequence++,
      capturedAt: DateTime.now().toUtc(),
      sampleRate: _config.sampleRate,
      channels: _config.channels,
      pcm16le: bytes,
    );
    _chunkController.add(chunk);

    final channel = _socketChannel;
    if (channel == null) {
      return;
    }

    switch (_config.payloadMode) {
      case SpeechEdgePayloadMode.rawPcm16leBinary:
        channel.sink.add(bytes);
        break;
      case SpeechEdgePayloadMode.jsonBase64:
        channel.sink.add(
          jsonEncode({
            'sequence': chunk.sequence,
            'capturedAtUtc': chunk.capturedAt.toIso8601String(),
            'sampleRate': chunk.sampleRate,
            'channels': chunk.channels,
            'durationMs': chunk.durationMs,
            'pcmBase64': base64Encode(chunk.pcm16le),
          }),
        );
        break;
    }
  }
}
