import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/project.dart';
import '../models/meeting.dart';
import '../models/requirements.dart';
import '../models/task.dart';

final firestoreServiceProvider =
    Provider<FirestoreService>((ref) => FirestoreService());

class FirestoreService {
  SupabaseClient get _db => Supabase.instance.client;

  /// Wraps any stream to silently swallow RealtimeSubscribeException.
  /// When the WebSocket drops, the StreamBuilder keeps the last known data
  /// instead of crashing.
  Stream<T> _safe<T>(Stream<T> stream) =>
      stream.handleError((_) {/* swallow realtime connection drops */});

  // ─── PROJECTS ───

  Stream<List<Project>> getProjects() {
    return _safe(_db
        .from('projects')
        .stream(primaryKey: ['id'])
        .order('fecha', ascending: false)
        .map((data) => data.map((e) => Project.fromMap(e)).toList()));
  }

  Future<String> createProject(Project project) async {
    final data = await _db
        .from('projects')
        .insert(project.toMap())
        .select('id')
        .single();
    return data['id'] as String;
  }

  Future<void> updateProject(String projectId, Map<String, dynamic> data) {
    return _db.from('projects').update(data).eq('id', projectId);
  }

  Future<void> deleteProject(String projectId) {
    return _db.from('projects').delete().eq('id', projectId);
  }

  // ─── MEETINGS ───

  Stream<List<Meeting>> getMeetings(String projectId) {
    return _safe(_db
        .from('meetings')
        .stream(primaryKey: ['id'])
        .eq('project_id', projectId)
        .order('created_at', ascending: false)
        .map((data) => data.map((e) => Meeting.fromMap(e)).toList()));
  }

  Future<String> createMeeting(String projectId, Meeting meeting) async {
    final map = meeting.toMap();
    map['project_id'] = projectId;
    final data = await _db
        .from('meetings')
        .insert(map)
        .select('id')
        .single();
    return data['id'] as String;
  }

  Future<void> updateMeeting(
      String projectId, String meetingId, Map<String, dynamic> data) {
    return _db.from('meetings').update(data).eq('id', meetingId);
  }

  Future<void> deleteMeeting(String meetingId) async {
    await _db.from('meetings').delete().eq('id', meetingId).select();
  }

  Stream<Meeting> getMeetingStream(String projectId, String meetingId) async* {
    // First: one-time REST fetch to get the CURRENT committed state.
    // This avoids race conditions where the realtime event fires before
    // the subscription is established (e.g. 'completado' event missed).
    try {
      final initial = await _db
          .from('meetings')
          .select()
          .eq('id', meetingId)
          .maybeSingle();
      if (initial != null) yield Meeting.fromMap(initial);
    } catch (_) {}

    // Then: subscribe to realtime for any future status changes.
    // Wrap in try-catch to handle WebSocket drops (code 1006) gracefully.
    try {
      await for (final data in _db
          .from('meetings')
          .stream(primaryKey: ['id'])
          .eq('id', meetingId)) {
        if (data.isNotEmpty) yield Meeting.fromMap(data.first);
      }
    } catch (_) {
      // Realtime connection dropped — do a final REST fetch so the UI
      // always reflects the latest DB state.
      try {
        final fallback = await _db
            .from('meetings')
            .select()
            .eq('id', meetingId)
            .maybeSingle();
        if (fallback != null) yield Meeting.fromMap(fallback);
      } catch (_) {}
    }
  }

  // ─── REQUIREMENTS ───

  Future<Requirements?> getRequirements(
      String projectId, String meetingId) async {
    final data = await _db
        .from('requirements')
        .select('data')
        .eq('meeting_id', meetingId)
        .maybeSingle();
    if (data == null) return null;
    return Requirements.fromJson(data['data'] as Map<String, dynamic>);
  }

  Stream<Requirements?> getRequirementsStream(
      String projectId, String meetingId) {
    return _safe(_db
        .from('requirements')
        .stream(primaryKey: ['id'])
        .eq('meeting_id', meetingId)
        .map((data) {
          if (data.isEmpty) return null;
          return Requirements.fromJson(
              data.first['data'] as Map<String, dynamic>);
        }));
  }

  Future<void> saveRequirements(
      String projectId, String meetingId, Map<String, dynamic> data) async {
    await _db.from('requirements').upsert({
      'meeting_id': meetingId,
      'project_id': projectId,
      'data': data,
    }).select();

    // Auto-generate tasks — wrapped in try-catch so it never blocks requirements saving
    try {
      await _generateTasksFromData(projectId, meetingId, data);
    } catch (_) {
      // tasks table might not exist yet — user needs to create it via SQL
    }
  }

  /// Generates tasks from a requirements map, skipping already-existing ones.
  Future<void> _generateTasksFromData(
      String projectId, String meetingId, Map<String, dynamic> data) async {
    final existing = await _db
        .from('tasks')
        .select('requirement_id')
        .eq('meeting_id', meetingId);
    final existingIds = (existing as List)
        .map((e) => (e['requirement_id'] as String?) ?? '')
        .toSet();

    final reqs = Requirements.fromJson(data);
    final newTasks = reqs.requisitosFuncionales
        .where((r) => r.id.isNotEmpty && !existingIds.contains(r.id))
        .map((r) => {
              'project_id': projectId,
              'meeting_id': meetingId,
              'requirement_id': r.id,
              'title': r.id,
              'description': r.descripcion,
              'status': 'pendiente',
              'priority': r.prioridad,
            })
        .toList();

    if (newTasks.isNotEmpty) {
      await _db.from('tasks').insert(newTasks);
    }
  }

  /// Call this to sync tasks from ALL meetings of a project (for retroactive generation).
  Future<int> syncTasksForProject(String projectId) async {
    int created = 0;
    final meetings = await _db
        .from('meetings')
        .select('id')
        .eq('project_id', projectId)
        .eq('status', 'completado');

    for (final m in (meetings as List)) {
      final meetingId = m['id'] as String;
      final req = await _db
          .from('requirements')
          .select('data')
          .eq('meeting_id', meetingId)
          .maybeSingle();
      if (req == null) continue;
      final data = req['data'] as Map<String, dynamic>?;
      if (data == null) continue;
      try {
        await _generateTasksFromData(projectId, meetingId, data);
        final reqs = Requirements.fromJson(data);
        created += reqs.requisitosFuncionales.length;
      } catch (_) {}
    }
    return created;
  }

  /// Sync tasks across ALL projects visible to the current user.
  Future<int> syncAllTasks() async {
    final projects = await _db.from('projects').select('id');
    int total = 0;
    for (final p in (projects as List)) {
      total += await syncTasksForProject(p['id'] as String);
    }
    return total;
  }

  // ─── TASKS ───

  Stream<List<Task>> getTasksForProject(String projectId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['id'])
        .eq('project_id', projectId)
        .order('created_at', ascending: true)
        .map((data) => data.map((e) => Task.fromMap(e)).toList());
  }

  Stream<List<Task>> getAllTasks(String userId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((data) => data.map((e) => Task.fromMap(e)).toList());
  }

  Future<void> updateTaskStatus(String taskId, String status) async {
    await _db.from('tasks').update({'status': status}).eq('id', taskId);
  }

  Future<void> updateTask(String taskId, Map<String, dynamic> data) async {
    await _db.from('tasks').update(data).eq('id', taskId);
  }

  Future<void> deleteTask(String taskId) async {
    await _db.from('tasks').delete().eq('id', taskId).select();
  }

  // ─── USERS ───

  Future<void> createOrUpdateUser(String uid, Map<String, dynamic> data) {
    data['id'] = uid;
    return _db.from('users').upsert(data);
  }
}
