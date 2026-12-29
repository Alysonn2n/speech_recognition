import 'package:record/record.dart';

const int transcriptionSampleRate = 16000;

const RecordConfig transcriptionRecordConfig = RecordConfig(
  encoder: AudioEncoder.pcm16bits,
  sampleRate: transcriptionSampleRate,
  numChannels: 1,
  autoGain: true,
  echoCancel: true,
  noiseSuppress: true,
);
