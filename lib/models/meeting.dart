class Meeting {
  final String id;
  final String projectId;
  final String? audioUrl;
  final String? transcription;
  final String? docxUrl;
  final String status; // pendiente, subiendo, procesando, completado, error
  final String? errorMessage;
  final DateTime createdAt;

  Meeting({
    required this.id,
    required this.projectId,
    this.audioUrl,
    this.transcription,
    this.docxUrl,
    this.status = 'pendiente',
    this.errorMessage,
    required this.createdAt,
  });

  factory Meeting.fromMap(Map<String, dynamic> data) {
    return Meeting(
      id: data['id'] as String,
      projectId: data['project_id'] as String,
      audioUrl: data['audio_url'] as String?,
      transcription: data['transcription'] as String?,
      docxUrl: data['docx_url'] as String?,
      status: data['status'] as String? ?? 'pendiente',
      errorMessage: data['error_message'] as String?,
      createdAt: DateTime.parse(data['created_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'audio_url': audioUrl,
      'transcription': transcription,
      'docx_url': docxUrl,
      'status': status,
      'error_message': errorMessage,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Meeting copyWith({
    String? audioUrl,
    String? transcription,
    String? docxUrl,
    String? status,
    String? errorMessage,
  }) {
    return Meeting(
      id: id,
      projectId: projectId,
      audioUrl: audioUrl ?? this.audioUrl,
      transcription: transcription ?? this.transcription,
      docxUrl: docxUrl ?? this.docxUrl,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt,
    );
  }
}
