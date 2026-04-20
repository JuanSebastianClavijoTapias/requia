class Task {
  final String id;
  final String projectId;
  final String? meetingId;
  final String requirementId; // e.g. 'RF-001'
  final String title;
  final String description;
  final String status; // 'pendiente', 'en_progreso', 'completado'
  final String priority; // 'Alta', 'Media', 'Baja'
  final DateTime createdAt;

  Task({
    required this.id,
    required this.projectId,
    this.meetingId,
    required this.requirementId,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.createdAt,
  });

  factory Task.fromMap(Map<String, dynamic> data) {
    return Task(
      id: data['id'] as String,
      projectId: data['project_id'] as String,
      meetingId: data['meeting_id'] as String?,
      requirementId: data['requirement_id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      status: data['status'] as String? ?? 'pendiente',
      priority: data['priority'] as String? ?? 'Media',
      createdAt: DateTime.parse(
          data['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'project_id': projectId,
      'meeting_id': meetingId,
      'requirement_id': requirementId,
      'title': title,
      'description': description,
      'status': status,
      'priority': priority,
    };
  }

  Task copyWith({String? status, String? priority, String? title}) {
    return Task(
      id: id,
      projectId: projectId,
      meetingId: meetingId,
      requirementId: requirementId,
      title: title ?? this.title,
      description: description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      createdAt: createdAt,
    );
  }
}
