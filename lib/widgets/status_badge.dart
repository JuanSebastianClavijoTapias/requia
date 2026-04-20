import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'activo' => (const Color(0xFF00FF9D), 'Activo'),
      'archivado' => (const Color(0xFF4A6070), 'Archivado'),
      'completado' => (const Color(0xFF00CFFF), 'Completado'),
      'procesando' => (const Color(0xFF0080FF), 'Procesando'),
      'subiendo' => (const Color(0xFFFFAA00), 'Subiendo'),
      'error' => (const Color(0xFFFF4D6A), 'Error'),
      'pendiente' => (const Color(0xFFFFAA00), 'Pendiente'),
      _ => (const Color(0xFF4A6070), status),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
