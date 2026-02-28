import 'dart:typed_data';

class SpeechEdgeChunk {
  const SpeechEdgeChunk({
    required this.sequence,
    required this.capturedAt,
    required this.sampleRate,
    required this.channels,
    required this.pcm16le,
  });

  final int sequence;
  final DateTime capturedAt;
  final int sampleRate;
  final int channels;
  final Uint8List pcm16le;

  double get durationMs {
    final samples = pcm16le.length / 2 / channels;
    return (samples / sampleRate) * 1000;
  }
}
