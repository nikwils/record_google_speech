import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_speech/config/recognition_config_v2.dart';
import 'package:google_speech/generated/google/cloud/speech/v2/cloud_speech.pb.dart';
import 'package:google_speech/speech_client_authenticator.dart';
import 'package:google_speech/speech_to_text_v2.dart';
import 'package:record_audio/audio_player.dart';
import 'package:record_audio/audio_recorder.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: const RecorderWidget());
  }
}

class RecorderWidget extends StatefulWidget {
  const RecorderWidget({super.key});

  @override
  State<RecorderWidget> createState() => _RecorderWidgetState();
}

class _RecorderWidgetState extends State<RecorderWidget> {
  String? audioPath;
  String text = '';

  RecognitionConfigV2 _getConfig() => RecognitionConfigV2(
    features: RecognitionFeatures(enableAutomaticPunctuation: true),
    autoDecodingConfig: AutoDetectDecodingConfig(),
    model: RecognitionModelV2.long,
    languageCodes: ['en-US'],
  );

  Future<List<int>> _getAudioContent(String filePath) async {
    try {
      final file = File(filePath);

      // Проверяем существование файла
      if (!await file.exists()) {
        throw Exception("Audio file does not exist: $filePath");
      }

      // Проверяем размер файла
      final fileSize = await file.length();
      print("Audio file size: $fileSize bytes");

      if (fileSize == 0) {
        throw Exception("Audio file is empty");
      }

      // Читаем файл асинхронно
      final audioBytes = await file.readAsBytes();
      print("Audio bytes loaded: ${audioBytes.length} bytes");

      return audioBytes;
    } catch (e) {
      rethrow;
    }
  }

  void recognize() async {
    try {
      final serviceAccount = ServiceAccount.fromString(
        (await rootBundle.loadString('assets/creds/stt_service_account.json')),
      );
      final speechToText = SpeechToTextV2.viaServiceAccount(
        serviceAccount,
        projectId: "dev-learn-english-ai",
      );
      final config = _getConfig();

      final stopwatch = Stopwatch()..start();

      if (audioPath == null || audioPath!.isEmpty) {
        print("No audio path provided");
        return;
      }

      print("Starting recognition for: $audioPath");

      // ПУТЬ К ФАЙЛУ
      final audio = await _getAudioContent(audioPath!);

      await speechToText.recognize(config, audio).then((value) {
        setState(() {
          text = value.results.map((e) => e.alternatives.first.transcript).join('\n');
        });
      });

      stopwatch.stop();
      print('Recognition completed in: ${stopwatch.elapsed}');
      print('Recognition time: ${stopwatch.elapsedMilliseconds}ms');
    } catch (e) {
      setState(() {
        text = "Error: ${e.toString()}";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Voice to Text')),
      body: Column(
        children: [
          // Показываем результат распознавания
          if (text.isNotEmpty)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SingleChildScrollView(child: Text(text, style: TextStyle(fontSize: 16))),
                  ),
                ),
              ),
            ),

          // Аудио плеер или рекордер
          Expanded(
            child: Center(
              child: audioPath != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 25),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AudioPlayer(
                            source: audioPath!,
                            onDelete: () {
                              if (!kIsWeb) {
                                try {
                                  File(audioPath!).deleteSync();
                                } catch (_) {}
                              }
                              setState(() {
                                audioPath = null;
                                text = '';
                              });
                            },
                          ),
                          SizedBox(height: 20),
                          ElevatedButton(onPressed: recognize, child: Text('Transcribe Audio')),
                        ],
                      ),
                    )
                  : Recorder(
                      onStop: (path) {
                        if (kDebugMode) print('Recorded file path: $path');
                        setState(() {
                          audioPath = path;
                          text = '';
                        });
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
