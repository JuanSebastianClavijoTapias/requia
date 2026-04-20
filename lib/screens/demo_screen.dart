import 'package:flutter/material.dart';
import '../models/project.dart';
import '../widgets/project_card.dart';
import 'login_screen.dart';

/// Pantalla de demo con datos ficticios (no requiere Firebase).
class DemoProjectsScreen extends StatelessWidget {
  const DemoProjectsScreen({super.key});

  static final List<Project> _demoProjects = [
    Project(
      id: 'demo-1',
      nombre: 'Sistema de Facturación',
      cliente: 'Empresa ABC S.A.',
      fecha: DateTime(2026, 4, 10),
      createdBy: 'demo@reqai.app',
      status: 'activo',
    ),
    Project(
      id: 'demo-2',
      nombre: 'App de Gestión de Turnos',
      cliente: 'Clínica Central',
      fecha: DateTime(2026, 3, 22),
      createdBy: 'demo@reqai.app',
      status: 'activo',
    ),
    Project(
      id: 'demo-3',
      nombre: 'Portal de Recursos Humanos',
      cliente: 'Corporación XYZ',
      fecha: DateTime(2026, 2, 5),
      createdBy: 'demo@reqai.app',
      status: 'completado',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ReqAI — Demo'),
        actions: [
          Chip(
            label: const Text('DEMO'),
            backgroundColor: Color(0xFF00CFFF),
            labelStyle: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Volver al login',
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF001A2E),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF00CFFF), size: 16),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Modo demo — configura Firebase para usar la app real.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF8BBFD4)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _demoProjects.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ProjectCard(
                    project: _demoProjects[index],
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Conecta Firebase para ver el detalle del proyecto.',
                          ),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Conecta Firebase para crear proyectos.'),
              duration: Duration(seconds: 2),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
