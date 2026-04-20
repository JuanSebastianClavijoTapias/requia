import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

final audioServiceProvider =
    Provider<AudioService>((ref) => AudioService());

class AudioService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentPath;

  /// Verifica si el micrófono tiene permiso.
  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  /// Inicia la grabación de audio.
  Future<void> startRecording() async {
    if (!await hasPermission()) {
      throw Exception('Permiso de micrófono denegado');
    }

    final dir = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    _currentPath = '${dir.path}/recording_$timestamp.m4a';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: _currentPath!,
    );
  }

  /// Detiene la grabación y retorna la ruta del archivo.
  Future<String?> stopRecording() async {
    final path = await _recorder.stop();
    return path;
  }

  /// Verifica si está grabando actualmente.
  Future<bool> isRecording() async {
    return await _recorder.isRecording();
  }

  /// Libera los recursos del recorder.
  void dispose() {
    _recorder.dispose();
  }
}
