enum SpeechEdgePayloadMode { rawPcm16leBinary, jsonBase64 }

class SpeechEdgeConfig {
  const SpeechEdgeConfig({
    this.sampleRate = 16000,
    this.channels = 1,
    this.chunkSizeBytes = 3200,
    this.streamBufferSize = 2048,
    this.echoCancellation = true,
    this.noiseSuppression = true,
    this.autoGainControl = true,
    this.payloadMode = SpeechEdgePayloadMode.rawPcm16leBinary,
    this.flushPartialChunkOnStop = true,
  });

  final int sampleRate;
  final int channels;
  final int chunkSizeBytes;
  final int streamBufferSize;
  final bool echoCancellation;
  final bool noiseSuppression;
  final bool autoGainControl;
  final SpeechEdgePayloadMode payloadMode;
  final bool flushPartialChunkOnStop;
}
