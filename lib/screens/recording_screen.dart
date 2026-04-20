import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/project.dart';
import '../models/meeting.dart';
import '../services/ai_service.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../services/firestore_service.dart';
import 'results_screen.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  final Project project;

  const RecordingScreen({super.key, required this.project});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen>
    with SingleTickerProviderStateMixin {
  bool _isRecording = false;
  bool _hasRecording = false;
  bool _isUploading = false;
  double _uploadProgress = 0;
  String? _recordedFilePath;
  String _processingStep = ''; // describe qué paso está ocurriendo

  // Timer
  Timer? _timer;
  int _elapsedSeconds = 0;

  // Animación de ondas
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  String get _formattedTime {
    final minutes = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _startRecording() async {
    try {
      final audioService = ref.read(audioServiceProvider);
      await audioService.startRecording();

      setState(() {
        _isRecording = true;
        _elapsedSeconds = 0;
      });

      _animationController.repeat();

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _elapsedSeconds++);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al iniciar grabación: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    _animationController.stop();

    final audioService = ref.read(audioServiceProvider);
    final path = await audioService.stopRecording();

    setState(() {
      _isRecording = false;
      _hasRecording = path != null;
      _recordedFilePath = path;
    });
  }

  Future<void> _uploadAndProcess() async {
    if (_recordedFilePath == null) return;

    setState(() {
      _isUploading = true;
      _processingStep = 'Subiendo audio...';
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final storageService   = ref.read(storageServiceProvider);
      final aiService        = ref.read(aiServiceProvider);

      // 1. Crear meeting
      final meeting = Meeting(
        id: '',
        projectId: widget.project.id,
        status: 'subiendo',
        createdAt: DateTime.now(),
      );
      final meetingId =
          await firestoreService.createMeeting(widget.project.id, meeting);

      // 2. Subir audio a Storage
      final audioUrl = await storageService.uploadAudio(
        audioFile: File(_recordedFilePath!),
        projectId: widget.project.id,
        meetingId: meetingId,
        onProgress: (progress) {
          setState(() => _uploadProgress = progress);
        },
      );

      await firestoreService.updateMeeting(
        widget.project.id, meetingId,
        {'audio_url': audioUrl, 'status': 'procesando'},
      );

      // 3. Transcribir con Groq Whisper
      setState(() => _processingStep = 'Transcribiendo audio con Whisper...');
      final transcription =
          await aiService.transcribeAudio(_recordedFilePath!);

      // 4. Extraer requisitos con Gemma
      setState(() => _processingStep = 'Extrayendo requisitos con IA...');
      final requirements =
          await aiService.extractRequirements(transcription);

      // 5. Guardar requisitos y actualizar estado
      await firestoreService.saveRequirements(
          widget.project.id, meetingId, requirements);
      await firestoreService.updateMeeting(
          widget.project.id, meetingId, {'status': 'completado'});

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ResultsScreen(
              projectId: widget.project.id,
              meetingId: meetingId,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grabar reunión'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Indicador visual / Ondas animadas
              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isRecording
                          ? Colors.red.withValues(alpha: 0.1)
                          : Colors.grey.withValues(alpha: 0.1),
                    ),
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (_isRecording) ...[
                            // Ondas animadas
                            ...List.generate(3, (index) {
                              final delay = index * 0.3;
                              final value =
                                  ((_animationController.value + delay) % 1.0);
                              return Container(
                                width: 80 + (value * 100),
                                height: 80 + (value * 100),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.red
                                        .withValues(alpha: 1.0 - value),
                                    width: 2,
                                  ),
                                ),
                              );
                            }),
                          ],
                          Icon(
                            _isRecording ? Icons.mic : Icons.mic_none,
                            size: 64,
                            color: _isRecording ? Colors.red : Colors.grey,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),

              // Timer
              Text(
                _formattedTime,
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                      fontFeatures: [const FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                _isRecording
                    ? 'Grabando...'
                    : _hasRecording
                        ? 'Grabación lista'
                        : 'Presiona para iniciar',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
              const SizedBox(height: 48),

              // Botón principal
              if (!_hasRecording && !_isUploading)
                SizedBox(
                  width: 200,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed:
                        _isRecording ? _stopRecording : _startRecording,
                    icon: Icon(
                        _isRecording ? Icons.stop : Icons.fiber_manual_record),
                    label: Text(_isRecording
                        ? 'Detener'
                        : 'Iniciar grabación'),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          _isRecording ? Colors.red[700] : null,
                    ),
                  ),
                ),

              // Botón subir
              if (_hasRecording && !_isUploading) ...[
                SizedBox(
                  width: 250,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: _uploadAndProcess,
                    icon: const Icon(Icons.cloud_upload),
                    label: const Text('Subir y procesar'),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _hasRecording = false;
                      _recordedFilePath = null;
                      _elapsedSeconds = 0;
                    });
                  },
                  child: const Text('Descartar y grabar de nuevo'),
                ),
              ],

              // Progreso de subida / procesamiento
              if (_isUploading) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: 280,
                  child: Column(
                    children: [
                      LinearProgressIndicator(
                        value: _processingStep.contains('Subiendo')
                            ? _uploadProgress
                            : null, // indeterminate durante transcripción/IA
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _processingStep.isNotEmpty
                            ? _processingStep
                            : 'Procesando...',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
