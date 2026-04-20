import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/project.dart';
import '../models/meeting.dart';
import '../services/ai_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../widgets/status_badge.dart';
import 'recording_screen.dart';
import 'results_screen.dart';
import 'mockup_screen.dart';

const _bg      = Color(0xFF060A0F);
const _surface = Color(0xFF0C1218);
const _border  = Color(0xFF1A3040);
const _cyan    = Color(0xFF00E5FF);
const _pink    = Color(0xFFFF2D78);
const _textHi  = Color(0xFFE8F4FF);
const _textMid = Color(0xFF6B9AAF);
const _textLo  = Color(0xFF243040);

class ProjectDetailScreen extends ConsumerStatefulWidget {
  final Project project;

  const ProjectDetailScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  final _transcriptionController = TextEditingController();

  @override
  void dispose() {
    _transcriptionController.dispose();
    super.dispose();
  }

  // ─── Eliminar grabación ────────────────────────────────────────────────────
  Future<void> _deleteMeeting(Meeting meeting) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Eliminar grabación',
            style: GoogleFonts.exo2(color: _textHi, fontWeight: FontWeight.w700)),
        content: Text(
          'Se eliminará esta grabación y su audio. Esta acción no se puede deshacer.',
          style: GoogleFonts.exo2(color: _textMid, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _pink),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar', style: GoogleFonts.exo2(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      // Intentar borrar audio del storage (no crítico si falla)
      if (meeting.audioUrl != null) {
        try {
          final storageService = ref.read(storageServiceProvider);
          await storageService.deleteAudio(
              widget.project.id, meeting.id);
        } catch (_) {}
      }
      await firestoreService.deleteMeeting(meeting.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Grabación eliminada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar: $e')),
        );
      }
    }
  }

  // ─── Transcripción manual ──────────────────────────────────────────────────
  Future<void> _showManualTranscription([String? existingMeetingId]) async {
    _transcriptionController.clear();
    bool processing = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Transcripción de reunión',
              style: GoogleFonts.exo2(
                  color: _textHi, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _cyan.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _cyan.withValues(alpha: 0.2)),
                  ),
                  child: Text(
                    'Pega o escribe el texto de la reunión. La IA extraerá los requisitos automáticamente.',
                    style: GoogleFonts.exo2(color: _textMid, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _transcriptionController,
                  maxLines: 10,
                  enabled: !processing,
                  style: GoogleFonts.exo2(color: _textHi, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Ej: "Necesitamos un sistema de login, gestión de usuarios, reportes mensuales..."',
                    hintStyle: GoogleFonts.exo2(
                        color: _textLo, fontSize: 12),
                    alignLabelWithHint: true,
                  ),
                ),
                if (processing) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _cyan),
                      ),
                      const SizedBox(width: 10),
                      Text('Extrayendo requisitos con IA...',
                          style: GoogleFonts.exo2(
                              color: _textMid, fontSize: 12)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: processing ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: processing
                  ? null
                  : () async {
                      final text = _transcriptionController.text.trim();
                      if (text.isEmpty) return;
                      setDlgState(() => processing = true);
                      try {
                        final meetingId = await _processTranscription(text, existingMeetingId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('¡Requisitos extraídos correctamente!')),
                          );
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ResultsScreen(
                                projectId: widget.project.id, meetingId: meetingId),
                          ));
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDlgState(() => processing = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
              child: const Text('EXTRAER REQUISITOS'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String> _processTranscription(
      String transcription, String? existingMeetingId) async {
    final firestoreService = ref.read(firestoreServiceProvider);
    final aiService = ref.read(aiServiceProvider);

    // Crear o usar meeting existente
    final String meetingId;
    if (existingMeetingId != null) {
      meetingId = existingMeetingId;
      await firestoreService.updateMeeting(
          widget.project.id, meetingId, {'status': 'procesando'});
    } else {
      final meeting = Meeting(
        id: '',
        projectId: widget.project.id,
        status: 'procesando',
        createdAt: DateTime.now(),
      );
      meetingId =
          await firestoreService.createMeeting(widget.project.id, meeting);
    }

    // Extraer requisitos
    final result = await aiService.extractRequirements(transcription);
    await firestoreService.saveRequirements(
        widget.project.id, meetingId, result);
    await firestoreService.updateMeeting(
        widget.project.id, meetingId, {'status': 'completado'});

    return meetingId;
  }

  @override
  Widget build(BuildContext context) {
    final firestoreService = ref.read(firestoreServiceProvider);
    final dateFormat = DateFormat('dd/MM/yyyy', 'es');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.nombre),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Maquetación IA',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MockupScreen(project: widget.project),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info del proyecto
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.project.cliente.toUpperCase(),
                            style: GoogleFonts.exo2(
                              color: _textMid,
                              fontSize: 10,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dateFormat.format(widget.project.fecha),
                            style: GoogleFonts.exo2(
                                color: _textLo, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(status: widget.project.status),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MockupScreen(project: widget.project),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Generar maquetación con IA'),
                  ),
                ),
              ],
            ),
          ),

          // Cabecera de grabaciones
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text(
                  'GRABACIONES',
                  style: GoogleFonts.exo2(
                    color: _textMid,
                    fontSize: 10,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                // Botón transcripción manual
                TextButton.icon(
                  onPressed: () => _showManualTranscription(),
                  icon: const Icon(Icons.edit_note, size: 16),
                  label: Text('Texto manual',
                      style: GoogleFonts.exo2(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: _cyan,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                  ),
                ),
              ],
            ),
          ),

          // Banner de estado de transcripción automática
          _buildTranscriptionBanner(),

          // Lista de meetings
          Expanded(
            child: StreamBuilder<List<Meeting>>(
              stream: firestoreService.getMeetings(widget.project.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: _cyan),
                  );
                }
                final meetings = snapshot.data ?? [];
                if (meetings.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.mic_off, size: 48, color: _textLo),
                        const SizedBox(height: 12),
                        Text('Sin grabaciones aún',
                            style: GoogleFonts.exo2(color: _textMid)),
                        const SizedBox(height: 4),
                        Text(
                          'Graba audio con + o añade transcripción manual',
                          style: GoogleFonts.exo2(
                              color: _textLo, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.builder(
                  padding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  itemCount: meetings.length,
                  itemBuilder: (context, index) =>
                      _buildMeetingTile(meetings[index]),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RecordingScreen(project: widget.project),
            ),
          );
        },
        icon: const Icon(Icons.mic),
        label: const Text('Grabar reunión'),
      ),
    );
  }

  // ─── Tile de reunión ──────────────────────────────────────────────────────
  Widget _buildMeetingTile(Meeting meeting) {
    final timeFormat = DateFormat('dd/MM/yyyy HH:mm', 'es');
    final canTranscribe =
        meeting.status == 'subiendo' || meeting.status == 'pendiente';

    return Dismissible(
      key: Key(meeting.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await _deleteMeeting(meeting);
        return false; // El Stream actualiza la lista automáticamente
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: _pink.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _pink.withValues(alpha: 0.4)),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline, color: _pink, size: 22),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _border),
        ),
        child: Column(
          children: [
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: _buildStatusIcon(meeting.status),
              title: Text(
                'Reunión ${timeFormat.format(meeting.createdAt)}',
                style: GoogleFonts.exo2(color: _textHi, fontSize: 13),
              ),
              subtitle: Text(
                _statusText(meeting.status),
                style: GoogleFonts.exo2(color: _textMid, fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Botón eliminar
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: _pink),
                    tooltip: 'Eliminar grabación',
                    onPressed: () => _deleteMeeting(meeting),
                  ),
                  const Icon(Icons.chevron_right, size: 16, color: _textLo),
                ],
              ),
              onTap: meeting.status == 'completado'
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ResultsScreen(
                            projectId: widget.project.id,
                            meetingId: meeting.id,
                          ),
                        ),
                      )
                  : null,
            ),
            // Botón de transcripción manual para reuniones sin procesar
            if (canTranscribe)
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _showManualTranscription(meeting.id),
                    icon: const Icon(Icons.edit_note, size: 15),
                    label: const Text('Añadir transcripción manual'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── Banner de estado de transcripción ────────────────────────────────────
  Widget _buildTranscriptionBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF001828),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _cyan.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, size: 14, color: _cyan),
              const SizedBox(width: 6),
              Text(
                'TRANSCRIPCIÓN AUTOMÁTICA',
                style: GoogleFonts.exo2(
                    color: _cyan,
                    fontSize: 10,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _bannerRow(
            icon: Icons.check_circle_outline,
            color: const Color(0xFF00F5A0),
            text: 'Extracción de requisitos con IA — activo (Gemma 4)',
          ),
          const SizedBox(height: 4),
          _bannerRow(
            icon: Icons.radio_button_unchecked,
            color: _textLo,
            text:
                'Transcripción automática de audio — requiere API de Whisper (Groq/OpenAI)',
          ),
          const SizedBox(height: 4),
          _bannerRow(
            icon: Icons.edit_note,
            color: _cyan,
            text:
                'Solución actual: usa "Texto manual" para pegar la transcripción',
          ),
        ],
      ),
    );
  }

  Widget _bannerRow(
      {required IconData icon,
      required Color color,
      required String text}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: GoogleFonts.exo2(color: _textMid, fontSize: 11)),
        ),
      ],
    );
  }

  Widget _buildStatusIcon(String status) {
    return switch (status) {
      'completado' =>
        const Icon(Icons.check_circle, color: Color(0xFF00F5A0), size: 22),
      'procesando' => const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: _cyan),
        ),
      'error' => const Icon(Icons.error_outline, color: _pink, size: 22),
      _ => const Icon(Icons.hourglass_empty,
          color: Color(0xFFFFD700), size: 22),
    };
  }

  String _statusText(String status) {
    return switch (status) {
      'completado' => 'Requisitos generados — toca para ver',
      'procesando' => 'Procesando con IA...',
      'error' => 'Error en el procesamiento',
      'subiendo' => 'Audio subido — pendiente de transcripción',
      _ => 'Pendiente',
    };
  }
}
