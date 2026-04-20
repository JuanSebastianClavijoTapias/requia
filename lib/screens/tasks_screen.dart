import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../services/firestore_service.dart';

// ─── Design tokens ─────────────────────────────────────────────────────────────
const _bg      = Color(0xFF060A0F);
const _surface = Color(0xFF0C1218);
const _surface2 = Color(0xFF111A24);
const _border  = Color(0xFF1A3040);
const _cyan    = Color(0xFF00E5FF);
const _pink    = Color(0xFFFF2D78);
const _textHi  = Color(0xFFE8F4FF);
const _textMid = Color(0xFF6B9AAF);
// ───────────────────────────────────────────────────────────────────────────────

const _statusAll = 'todos';
const _statuses = ['todos', 'pendiente', 'en_progreso', 'completado'];

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  String _filterStatus = _statusAll;
  String? _filterProjectId;
  bool _syncing = false;

  Future<void> _syncTasks() async {
    setState(() => _syncing = true);
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final count = await firestoreService.syncAllTasks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count > 0
                  ? 'Sincronización completada. Tareas procesadas: $count'
                  : 'Todo actualizado — no hay nuevas tareas',
            ),
            backgroundColor: count > 0 ? _cyan.withValues(alpha: 0.2) : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al sincronizar: $e'),
            backgroundColor: _pink.withValues(alpha: 0.2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestoreService = ref.read(firestoreServiceProvider);

    return StreamBuilder<List<Project>>(
      stream: firestoreService.getProjects(),
      builder: (context, projectSnap) {
        final projects = projectSnap.data ?? [];

        return StreamBuilder<List<Task>>(
          stream: firestoreService.getAllTasks(''),
          builder: (context, taskSnap) {
            if (taskSnap.hasError) {
              // Likely the tasks table doesn't exist yet
              return _TableMissingBanner(onSync: _syncTasks, syncing: _syncing);
            }

            if (taskSnap.connectionState == ConnectionState.waiting &&
                !taskSnap.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: _cyan),
              );
            }

            final allTasks = taskSnap.data ?? [];

            // Apply filters
            final filtered = allTasks.where((t) {
              final statusOk = _filterStatus == _statusAll ||
                  t.status == _filterStatus;
              final projectOk = _filterProjectId == null ||
                  t.projectId == _filterProjectId;
              return statusOk && projectOk;
            }).toList();

            // Stats
            final total = allTasks.length;
            final done =
                allTasks.where((t) => t.status == 'completado').length;
            final inProgress =
                allTasks.where((t) => t.status == 'en_progreso').length;
            final pending =
                allTasks.where((t) => t.status == 'pendiente').length;

            return CustomScrollView(
              slivers: [
                // ── Sync button + Stats header ────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              _StatChip(
                                label: 'Total',
                                value: total,
                                color: _textMid,
                              ),
                              const SizedBox(width: 8),
                              _StatChip(
                                label: 'Pendientes',
                                value: pending,
                                color: _pink,
                              ),
                              const SizedBox(width: 8),
                              _StatChip(
                                label: 'En progreso',
                                value: inProgress,
                                color: const Color(0xFFFFAA00),
                              ),
                              const SizedBox(width: 8),
                              _StatChip(
                                label: 'Completadas',
                                value: done,
                                color: const Color(0xFF00F5A0),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Sync button
                        Tooltip(
                          message: 'Sincronizar tareas desde requisitos',
                          child: GestureDetector(
                            onTap: _syncing ? null : _syncTasks,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: _syncing ? _cyan : _border,
                                    width: 0.5),
                              ),
                              child: _syncing
                                  ? const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: CircularProgressIndicator(
                                          color: _cyan, strokeWidth: 2),
                                    )
                                  : const Icon(Icons.sync,
                                      size: 18, color: _cyan),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Progress bar ──────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _ProgressBar(done: done, total: total),
                  ),
                ),

                // ── Filters ───────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      // Status filter chips
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          children: _statuses.map((s) {
                            final selected = _filterStatus == s;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _FilterChip(
                                label: _statusLabel(s),
                                selected: selected,
                                color: _statusColor(s),
                                onTap: () =>
                                    setState(() => _filterStatus = s),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Project filter
                      if (projects.isNotEmpty)
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _FilterChip(
                                  label: 'Todos los proyectos',
                                  selected: _filterProjectId == null,
                                  color: _cyan,
                                  onTap: () => setState(
                                      () => _filterProjectId = null),
                                ),
                              ),
                              ...projects.map((p) {
                                final sel = _filterProjectId == p.id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _FilterChip(
                                    label: p.nombre,
                                    selected: sel,
                                    color: _cyan,
                                    onTap: () => setState(
                                        () => _filterProjectId = p.id),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),

                // ── Empty state ───────────────────────────────────────────
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.task_alt,
                              size: 64,
                              color: _textMid.withValues(alpha: 0.3)),
                          const SizedBox(height: 16),
                          Text(
                            allTasks.isEmpty
                                ? 'No hay tareas aún'
                                : 'Sin resultados',
                            style: GoogleFonts.exo2(
                                color: _textMid, fontSize: 15),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            allTasks.isEmpty
                                ? 'Las tareas se generan automáticamente\nal procesar los requisitos de una reunión'
                                : 'Prueba cambiando los filtros',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.exo2(
                                color: _textMid.withValues(alpha: 0.6),
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Task list ─────────────────────────────────────────────
                if (filtered.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final task = filtered[index];
                          final project = projects.firstWhere(
                            (p) => p.id == task.projectId,
                            orElse: () => Project(
                              id: '',
                              nombre: '—',
                              cliente: '',
                              fecha: DateTime.now(),
                              createdBy: '',
                            ),
                          );
                          return _TaskCard(
                            task: task,
                            projectName: project.nombre,
                            onTap: () => _showTaskDetail(
                              context,
                              task,
                              project.nombre,
                              firestoreService,
                            ),
                            onStatusChanged: (newStatus) async {
                              await firestoreService.updateTaskStatus(
                                  task.id, newStatus);
                            },
                            onDelete: () async {
                              final confirmed =
                                  await _confirmDelete(context);
                              if (confirmed) {
                                await firestoreService
                                    .deleteTask(task.id);
                              }
                            },
                          );
                        },
                        childCount: filtered.length,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _showTaskDetail(
    BuildContext context,
    Task task,
    String projectName,
    FirestoreService firestoreService,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TaskDetailSheet(
        task: task,
        projectName: projectName,
        onStatusChanged: (newStatus) async {
          await firestoreService.updateTaskStatus(task.id, newStatus);
        },
        onDelete: () async {
          Navigator.pop(context);
          final confirmed = await _confirmDelete(context);
          if (confirmed) await firestoreService.deleteTask(task.id);
        },
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Eliminar tarea'),
            content: const Text('¿Eliminar esta tarea? Esta acción no se puede deshacer.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: _pink),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;
  }
}

// ─── Widgets ───────────────────────────────────────────────────────────────────

class _StatChip extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _StatChip(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              value.toString(),
              style: GoogleFonts.orbitron(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.exo2(color: _textMid, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final int done;
  final int total;

  const _ProgressBar({required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : done / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Progreso global',
                style: GoogleFonts.exo2(color: _textMid, fontSize: 11)),
            Text(
              '${(pct * 100).round()}%',
              style: GoogleFonts.orbitron(
                  color: _cyan, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: _border,
            valueColor: const AlwaysStoppedAnimation<Color>(_cyan),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChip(
      {required this.label,
      required this.selected,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.15)
              : _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : _border,
            width: selected ? 1.0 : 0.5,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.exo2(
              color: selected ? color : _textMid,
              fontSize: 12,
              fontWeight:
                  selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final Task task;
  final String projectName;
  final VoidCallback onTap;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onDelete;

  const _TaskCard({
    required this.task,
    required this.projectName,
    required this.onTap,
    required this.onStatusChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(task.status);
    final priorityColor = _priorityColor(task.priority);

    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9.5),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left accent strip
              Container(width: 3, color: statusColor),
              // Card content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
            // Header row
            Row(
              children: [
                // Requirement ID badge
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: _cyan.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: _cyan.withValues(alpha: 0.3), width: 0.5),
                  ),
                  child: Text(
                    task.requirementId,
                    style: GoogleFonts.orbitron(
                        color: _cyan,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1),
                  ),
                ),
                const SizedBox(width: 8),
                // Priority badge
                _PriorityBadge(
                    priority: task.priority, color: priorityColor),
                const Spacer(),
                // Status menu
                _StatusDropdown(
                  current: task.status,
                  onChanged: onStatusChanged,
                ),
                const SizedBox(width: 4),
                // Delete
                GestureDetector(
                  onTap: onDelete,
                  child: Icon(Icons.delete_outline,
                      size: 17,
                      color: _textMid.withValues(alpha: 0.5)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Description
            Text(
              task.description,
              style: GoogleFonts.exo2(color: _textHi, fontSize: 13),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            // Project chip
            Row(
              children: [
                Icon(Icons.folder_outlined,
                    size: 12,
                    color: _textMid.withValues(alpha: 0.6)),
                const SizedBox(width: 4),
                Text(
                  projectName,
                  style: GoogleFonts.exo2(
                      color: _textMid, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
            ),  // Expanded
            ],  // Row children
          ),    // Row
        ),      // IntrinsicHeight
      ),        // ClipRRect
      ),        // Container
    );          // GestureDetector
  }
}

// ─── Task Detail Modal ─────────────────────────────────────────────────────────

class _TaskDetailSheet extends StatelessWidget {
  final Task task;
  final String projectName;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onDelete;

  const _TaskDetailSheet({
    required this.task,
    required this.projectName,
    required this.onStatusChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(task.status);
    final priorityColor = _priorityColor(task.priority);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: _border, width: 0.5),
        ),
        child: Column(
          children: [
            // ── Drag handle ──
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // ── Header ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status strip + ID
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _cyan.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                              color: _cyan.withValues(alpha: 0.3), width: 0.5),
                        ),
                        child: Text(
                          task.requirementId,
                          style: GoogleFonts.orbitron(
                              color: _cyan,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      task.title,
                      style: GoogleFonts.orbitron(
                          color: _textHi,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _surface2,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _border, width: 0.5),
                      ),
                      child: const Icon(Icons.close,
                          size: 16, color: _textMid),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ── Status + priority row ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  // Status pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                          width: 0.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _statusLabel(task.status),
                          style: GoogleFonts.exo2(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Priority badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: priorityColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: priorityColor.withValues(alpha: 0.4),
                          width: 0.5),
                    ),
                    child: Text(
                      '${task.priority} prioridad',
                      style: GoogleFonts.exo2(
                          color: priorityColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  // Project
                  Row(
                    children: [
                      Icon(Icons.folder_outlined,
                          size: 13, color: _textMid.withValues(alpha: 0.7)),
                      const SizedBox(width: 4),
                      Text(projectName,
                          style:
                              GoogleFonts.exo2(color: _textMid, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(color: _border, thickness: 0.5, height: 0),
            // ── Scrollable body ──
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                children: [
                  // Description
                  _SectionLabel('Descripción'),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _surface2,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _border, width: 0.5),
                    ),
                    child: SelectableText(
                      task.description.isNotEmpty
                          ? task.description
                          : '—',
                      style: GoogleFonts.exo2(
                          color: _textHi, fontSize: 13, height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Change status section
                  _SectionLabel('Cambiar estado'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final s in ['pendiente', 'en_progreso', 'completado'])
                        Expanded(
                          child: _StatusButton(
                            label: _statusLabel(s),
                            color: _statusColor(s),
                            selected: task.status == s,
                            onTap: () {
                              if (task.status != s) onStatusChanged(s);
                              Navigator.pop(context);
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  // Created at
                  _SectionLabel('Fecha de creación'),
                  const SizedBox(height: 8),
                  Text(
                    _formatDate(task.createdAt),
                    style:
                        GoogleFonts.exo2(color: _textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 32),
                  // Delete button
                  OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline,
                        size: 16, color: _pink),
                    label: Text('Eliminar tarea',
                        style: GoogleFonts.exo2(color: _pink)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                          color: _pink.withValues(alpha: 0.4)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.orbitron(
          color: _textMid,
          fontSize: 9,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.4),
    );
  }
}

class _StatusButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _StatusButton({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.18) : _surface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : _border,
            width: selected ? 1.0 : 0.5,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: GoogleFonts.exo2(
                  color: selected ? color : _textMid,
                  fontSize: 10,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w400),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final String priority;
  final Color color;
  const _PriorityBadge({required this.priority, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.5),
      ),
      child: Text(
        priority.toUpperCase(),
        style: GoogleFonts.exo2(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8),
      ),
    );
  }
}

class _StatusDropdown extends StatelessWidget {
  final String current;
  final ValueChanged<String> onChanged;

  const _StatusDropdown({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final result = await showMenu<String>(
          context: context,
          position: _buttonPosition(context),
          color: _surface2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: _border),
          ),
          items: [
            _statusMenuItem('pendiente'),
            _statusMenuItem('en_progreso'),
            _statusMenuItem('completado'),
          ],
        );
        if (result != null && result != current) {
          onChanged(result);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: _statusColor(current).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: _statusColor(current).withValues(alpha: 0.4),
              width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: _statusColor(current),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _statusLabel(current),
              style: GoogleFonts.exo2(
                  color: _statusColor(current),
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more,
                size: 13, color: _statusColor(current)),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _statusMenuItem(String value) {
    final color = _statusColor(value);
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Text(
            _statusLabel(value),
            style: GoogleFonts.exo2(color: _textHi, fontSize: 13),
          ),
          if (value == current) ...[
            const Spacer(),
            Icon(Icons.check, size: 14, color: color),
          ],
        ],
      ),
    );
  }

  RelativeRect _buttonPosition(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return RelativeRect.fill;
    final offset = box.localToGlobal(Offset.zero);
    return RelativeRect.fromLTRB(
        offset.dx, offset.dy + box.size.height, offset.dx + 200, 0);
  }
}

// ─── Table-missing banner ──────────────────────────────────────────────────────

class _TableMissingBanner extends StatelessWidget {
  final VoidCallback onSync;
  final bool syncing;

  const _TableMissingBanner({required this.onSync, required this.syncing});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.table_chart_outlined,
                size: 56, color: _pink.withValues(alpha: 0.5)),
            const SizedBox(height: 20),
            Text(
              'Tabla de tareas no encontrada',
              style: GoogleFonts.orbitron(
                  color: _textHi, fontSize: 14, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Ejecuta este SQL en Supabase → SQL Editor:',
              style: GoogleFonts.exo2(color: _textMid, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: SelectableText(
                'CREATE TABLE tasks (\n'
                '  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,\n'
                '  project_id uuid REFERENCES projects(id) ON DELETE CASCADE,\n'
                '  meeting_id uuid REFERENCES meetings(id) ON DELETE SET NULL,\n'
                '  requirement_id text DEFAULT \'\',\n'
                '  title text NOT NULL DEFAULT \'\',\n'
                '  description text DEFAULT \'\',\n'
                '  status text DEFAULT \'pendiente\',\n'
                '  priority text DEFAULT \'Media\',\n'
                '  created_at timestamptz DEFAULT now()\n'
                ');\n'
                'ALTER TABLE tasks DISABLE ROW LEVEL SECURITY;\n'
                'ALTER PUBLICATION supabase_realtime ADD TABLE tasks;',
                style: GoogleFonts.exo2(
                    color: _cyan, fontSize: 10, height: 1.6),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: syncing ? null : onSync,
              icon: syncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.sync, size: 16),
              label: Text(syncing
                  ? 'Sincronizando...'
                  : 'Sincronizar desde requisitos'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Helpers ───────────────────────────────────────────────────────────────────

String _statusLabel(String status) {
  switch (status) {
    case 'pendiente':
      return 'Pendiente';
    case 'en_progreso':
      return 'En progreso';
    case 'completado':
      return 'Completado';
    case 'todos':
      return 'Todos';
    default:
      return status;
  }
}

Color _statusColor(String status) {
  switch (status) {
    case 'pendiente':
      return _pink;
    case 'en_progreso':
      return const Color(0xFFFFAA00);
    case 'completado':
      return const Color(0xFF00F5A0);
    default:
      return _textMid;
  }
}

Color _priorityColor(String priority) {
  switch (priority) {
    case 'Alta':
      return _pink;
    case 'Media':
      return const Color(0xFFFFAA00);
    case 'Baja':
      return const Color(0xFF00F5A0);
    default:
      return _textMid;
  }
}
