class Project {
  final String id;
  final String nombre;
  final String cliente;
  final DateTime fecha;
  final String createdBy;
  final String status; // activo, archivado

  Project({
    required this.id,
    required this.nombre,
    required this.cliente,
    required this.fecha,
    required this.createdBy,
    this.status = 'activo',
  });

  factory Project.fromMap(Map<String, dynamic> data) {
    return Project(
      id: data['id'] as String,
      nombre: data['nombre'] as String? ?? '',
      cliente: data['cliente'] as String? ?? '',
      fecha: DateTime.parse(data['fecha'] as String),
      createdBy: data['created_by'] as String? ?? '',
      status: data['status'] as String? ?? 'activo',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nombre': nombre,
      'cliente': cliente,
      'fecha': fecha.toIso8601String(),
      'created_by': createdBy,
      'status': status,
    };
  }
}
