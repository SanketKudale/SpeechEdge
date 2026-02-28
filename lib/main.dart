import 'dart:async';

import 'package:flutter/material.dart';

import 'speech_edge.dart';

void main() {
  runApp(const SpeechEdgeDemoApp());
}

class SpeechEdgeDemoApp extends StatelessWidget {
  const SpeechEdgeDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpeechEdge Demo',
      home: const SpeechEdgeHomePage(),
      theme: ThemeData(colorSchemeSeed: Colors.teal),
    );
  }
}

class SpeechEdgeHomePage extends StatefulWidget {
  const SpeechEdgeHomePage({super.key});

  @override
  State<SpeechEdgeHomePage> createState() => _SpeechEdgeHomePageState();
}

class _SpeechEdgeHomePageState extends State<SpeechEdgeHomePage> {
  final _uriController = TextEditingController(
    text: 'ws://localhost:8080/stream',
  );
  final _logs = <String>[];

  late final SpeechEdgeClient _client;
  StreamSubscription<SpeechEdgeChunk>? _chunkSubscription;
  StreamSubscription<dynamic>? _socketMessageSubscription;

  int _chunksSent = 0;
  int _bytesSent = 0;

  @override
  void initState() {
    super.initState();
    _client = SpeechEdgeClient(
      config: const SpeechEdgeConfig(
        sampleRate: 16000,
        channels: 1,
        chunkSizeBytes: 3200,
        streamBufferSize: 2048,
        echoCancellation: true,
        noiseSuppression: true,
        autoGainControl: true,
        payloadMode: SpeechEdgePayloadMode.rawPcm16leBinary,
      ),
    );

    _chunkSubscription = _client.chunks.listen(
      (chunk) {
        if (!mounted) return;
        setState(() {
          _chunksSent += 1;
          _bytesSent += chunk.pcm16le.length;
        });
      },
      onError: (error) {
        _appendLog('Chunk stream error: $error');
      },
    );

    _socketMessageSubscription = _client.incomingSocketMessages.listen(
      (message) {
        _appendLog('WS <= $message');
      },
      onError: (error) {
        _appendLog('WS error: $error');
      },
    );
  }

  @override
  void dispose() {
    unawaited(_chunkSubscription?.cancel());
    unawaited(_socketMessageSubscription?.cancel());
    unawaited(_client.dispose());
    _uriController.dispose();
    super.dispose();
  }

  Future<void> _connectSocket() async {
    try {
      await _client.connectWebSocket(Uri.parse(_uriController.text.trim()));
      _appendLog('Connected to WebSocket.');
      if (mounted) {
        setState(() {});
      }
    } catch (error) {
      _appendLog('Connect failed: $error');
    }
  }

  Future<void> _disconnectSocket() async {
    await _client.disconnectWebSocket();
    _appendLog('Disconnected from WebSocket.');
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _startCapture() async {
    try {
      await _client.startCapture();
      _appendLog('Capture started.');
      if (mounted) {
        setState(() {});
      }
    } catch (error) {
      _appendLog('Start capture failed: $error');
    }
  }

  Future<void> _stopCapture() async {
    await _client.stopCapture();
    _appendLog('Capture stopped.');
    if (mounted) {
      setState(() {});
    }
  }

  void _appendLog(String message) {
    if (!mounted) return;
    setState(() {
      _logs.insert(0, '${DateTime.now().toIso8601String()}  $message');
      if (_logs.length > 50) {
        _logs.removeLast();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SpeechEdge Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _uriController,
              decoration: const InputDecoration(
                labelText: 'WebSocket URL',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: _client.isSocketConnected ? null : _connectSocket,
                  child: const Text('Connect WS'),
                ),
                FilledButton.tonal(
                  onPressed: _client.isSocketConnected
                      ? _disconnectSocket
                      : null,
                  child: const Text('Disconnect WS'),
                ),
                FilledButton(
                  onPressed: _client.isCapturing ? null : _startCapture,
                  child: const Text('Start Capture'),
                ),
                FilledButton.tonal(
                  onPressed: _client.isCapturing ? _stopCapture : null,
                  child: const Text('Stop Capture'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Capturing: ${_client.isCapturing}'),
            Text('WS Connected: ${_client.isSocketConnected}'),
            Text('Chunks: $_chunksSent'),
            Text('Bytes streamed: $_bytesSent'),
            const SizedBox(height: 12),
            const Text('Logs'),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: _logs.length,
                itemBuilder: (context, index) {
                  return Text(_logs[index]);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
