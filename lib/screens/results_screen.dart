import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../models/meeting.dart';
import '../models/requirements.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../widgets/requirements_viewer.dart';
import '../widgets/mermaid_preview.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  final String projectId;
  final String meetingId;

  const ResultsScreen({
    super.key,
    required this.projectId,
    required this.meetingId,
  });

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _downloadDocx(Requirements req) async {
    setState(() => _downloading = true);
    try {
      final storageService = ref.read(storageServiceProvider);
      final path = await storageService.downloadDocx(
          widget.projectId, widget.meetingId, req);
      await OpenFilex.open(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al exportar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _shareDocx(Requirements req) async {
    try {
      final storageService = ref.read(storageServiceProvider);
      final path = await storageService.downloadDocx(
          widget.projectId, widget.meetingId, req);
      await Share.shareXFiles([XFile(path)],
          text: 'Documento de requisitos - ReqAI');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al compartir: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestoreService = ref.read(firestoreServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultados'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.text_snippet), text: 'Transcripción'),
            Tab(icon: Icon(Icons.checklist), text: 'Requisitos'),
            Tab(icon: Icon(Icons.schema_outlined), text: 'Diagrama'),
            Tab(icon: Icon(Icons.description), text: 'Documento'),
          ],
        ),
      ),
      body: StreamBuilder<Requirements?>(
        // Outer: requirements stream — if data exists, always show tabs
        // regardless of meeting status (guards against race conditions)
        stream: firestoreService.getRequirementsStream(
            widget.projectId, widget.meetingId),
        builder: (context, reqSnapshot) {
          final requirementsReady =
              reqSnapshot.hasData && reqSnapshot.data != null;

          return StreamBuilder<Meeting>(
            stream: firestoreService.getMeetingStream(
                widget.projectId, widget.meetingId),
            builder: (context, meetingSnapshot) {
              // If requirements exist, skip all loading/processing states
              // and jump straight to the TabBarView
              if (!requirementsReady) {
                if (meetingSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!meetingSnapshot.hasData) {
                  return const Center(child: Text('Reunión no encontrada'));
                }

                final meeting = meetingSnapshot.data!;

                if (meeting.status == 'procesando' ||
                    meeting.status == 'subiendo') {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 24),
                        Text(
                          meeting.status == 'subiendo'
                              ? 'Subiendo audio...'
                              : 'Procesando con IA...',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Esto puede tomar unos minutos',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  );
                }

                if (meeting.status == 'error') {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        const Text('Error en el procesamiento'),
                        if (meeting.errorMessage != null) ...[
                          const SizedBox(height: 8),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              meeting.errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }
              }

              // ── Show tabs — either meeting is completado or requirements already exist ──
              final transcription =
                  meetingSnapshot.data?.transcription ?? '';

              return TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Transcripción
                  _TranscriptionTab(transcription: transcription),

                  // Tab 2: Requisitos
                  reqSnapshot.hasData && reqSnapshot.data != null
                      ? RequirementsViewer(requirements: reqSnapshot.data!)
                      : const Center(
                          child: Text('Requisitos no disponibles')),

                  // Tab 3: Diagrama
                  MermaidPreview(
                      mermaidCode: reqSnapshot.data?.mermaidFlow ?? ''),

                  // Tab 4: Documento
                  StreamBuilder<Requirements?>(
                    stream: firestoreService.getRequirementsStream(
                        widget.projectId, widget.meetingId),
                    builder: (context, docSnapshot) {
                      final req = docSnapshot.data;
                      return _DocumentTab(
                        downloading: _downloading,
                        onDownload:
                            req != null ? () => _downloadDocx(req) : null,
                        onShare: req != null ? () => _shareDocx(req) : null,
                      );
                    },
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _TranscriptionTab extends StatelessWidget {
  final String? transcription;

  const _TranscriptionTab({this.transcription});

  @override
  Widget build(BuildContext context) {
    if (transcription == null || transcription!.isEmpty) {
      return const Center(child: Text('Transcripción no disponible'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SelectableText(
        transcription!,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              height: 1.6,
            ),
      ),
    );
  }
}

class _DocumentTab extends StatelessWidget {
  final bool downloading;
  final VoidCallback? onDownload;
  final VoidCallback? onShare;

  const _DocumentTab({
    required this.downloading,
    required this.onDownload,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.description,
              size: 80, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text(
            'Documento de requisitos listo',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Exporta o comparte el documento de requisitos',
            style: TextStyle(color: Colors.grey[600]),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: 220,
            child: FilledButton.icon(
              onPressed: downloading ? null : onDownload,
              icon: downloading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download),
              label: Text(downloading ? 'Exportando...' : 'Exportar documento'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 220,
            child: OutlinedButton.icon(
              onPressed: onShare,
              icon: const Icon(Icons.share),
              label: const Text('Compartir'),
            ),
          ),
        ],
      ),
    );
  }
}
