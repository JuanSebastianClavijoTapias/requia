import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/project.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/project_card.dart';
import 'project_detail_screen.dart';
import 'tasks_screen.dart';

const _cyan    = Color(0xFF00E5FF);
const _bg      = Color(0xFF060A0F);
const _surface = Color(0xFF0C1218);
const _border  = Color(0xFF1A3040);
const _textMid = Color(0xFF6B9AAF);
const _pink    = Color(0xFFFF2D78);

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authService = ref.read(authServiceProvider);
    final user = authService.currentUser;

    return Scaffold(
      appBar: AppBar(
      title: Text(_currentIndex == 0
          ? 'PROYECTOS'
          : _currentIndex == 1
              ? 'TAREAS'
              : 'PERFIL'),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu, size: 20),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
      ),
      drawer: Drawer(
        backgroundColor: _surface,
        width: 260,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Header del drawer
            Container(
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
              decoration: const BoxDecoration(
                color: _bg,
                border: Border(bottom: BorderSide(color: _border, width: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF001828),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _cyan.withValues(alpha: 0.6)),
                        ),
                        child: const Icon(Icons.auto_awesome, size: 18, color: _cyan),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'REQAI',
                        style: GoogleFonts.orbitron(
                          color: _cyan,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 7, color: Color(0xFF00F5A0)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            user?.email ?? '',
                            style: GoogleFonts.exo2(
                                color: _textMid, fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _drawerTile(
              icon: Icons.folder_outlined,
              label: 'Proyectos',
              selected: _currentIndex == 0,
              onTap: () {
                setState(() => _currentIndex = 0);
                Navigator.pop(context);
              },
            ),
            _drawerTile(
              icon: Icons.task_outlined,
              label: 'Tareas',
              selected: _currentIndex == 1,
              onTap: () {
                setState(() => _currentIndex = 1);
                Navigator.pop(context);
              },
            ),
            _drawerTile(
              icon: Icons.person_outline,
              label: 'Mi perfil',
              selected: _currentIndex == 2,
              onTap: () {
                setState(() => _currentIndex = 2);
                Navigator.pop(context);
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Divider(color: _border, thickness: 0.5),
            ),
            _drawerTile(
              icon: Icons.logout,
              label: 'Cerrar sesión',
              isDestructive: true,
              onTap: () async {
                Navigator.pop(context); // cerrar drawer primero
                await authService.logout();
                // authStateProvider en main.dart redirige automáticamente a LoginScreen
              },
            ),
          ],
        ),
      ),
      body: _currentIndex == 0
          ? _buildProjects()
          : _currentIndex == 1
              ? const TasksScreen()
              : _buildProfile(user),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateProjectDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo proyecto'),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: _border, width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.folder_outlined),
              activeIcon: Icon(Icons.folder),
              label: 'Proyectos',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.task_outlined),
              activeIcon: Icon(Icons.task),
              label: 'Tareas',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjects() {
    final firestoreService = ref.read(firestoreServiceProvider);
    return StreamBuilder<List<Project>>(
      stream: firestoreService.getProjects(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF00CFFF)),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Color(0xFFFF4D6A)),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final projects = snapshot.data ?? [];

        if (projects.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.folder_open, size: 64, color: Color(0xFF1E3A4A)),
                SizedBox(height: 16),
                Text(
                  'No hay proyectos aún',
                  style: TextStyle(color: Color(0xFF8BBFD4), fontSize: 16),
                ),
                SizedBox(height: 8),
                Text(
                  'Toca + para crear tu primer proyecto',
                  style: TextStyle(color: Color(0xFF1E3A4A), fontSize: 13),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: projects.length,
          itemBuilder: (context, index) {
            final project = projects[index];
            return ProjectCard(
              project: project,
              index: index,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProjectDetailScreen(project: project),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildProfile(dynamic user) {
    final authService = ref.read(authServiceProvider);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: const Color(0xFF002233),
              child: Text(
                (user?.email ?? '?')[0].toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF00CFFF),
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          _profileItem(Icons.email_outlined, 'Correo', user?.email ?? '—'),
          const SizedBox(height: 12),
          _profileItem(Icons.badge_outlined, 'ID de usuario', user?.id ?? '—'),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await authService.logout();
                // authStateProvider en main.dart redirige automáticamente
              },
              icon: const Icon(Icons.logout, color: Color(0xFFFF4D6A)),
              label: const Text(
                'Cerrar sesión',
                style: TextStyle(color: Color(0xFFFF4D6A)),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFFF4D6A)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileItem(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1620),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E3A4A)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF00CFFF), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFF8BBFD4), fontSize: 12)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        color: Color(0xFFE0F4FF), fontSize: 14),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateProjectDialog(BuildContext context) {
    final nombreController = TextEditingController();
    final clienteController = TextEditingController();
    String? errorText;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuevo proyecto'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (errorText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    errorText!,
                    style: const TextStyle(
                        color: Color(0xFFFF4D6A), fontSize: 13),
                  ),
                ),
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre del proyecto',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: clienteController,
                decoration: const InputDecoration(
                  labelText: 'Nombre del cliente',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final nombre = nombreController.text.trim();
                final cliente = clienteController.text.trim();
                if (nombre.isEmpty || cliente.isEmpty) return;

                try {
                  final authService = ref.read(authServiceProvider);
                  final firestoreService = ref.read(firestoreServiceProvider);

                  final project = Project(
                    id: '',
                    nombre: nombre,
                    cliente: cliente,
                    fecha: DateTime.now(),
                    createdBy: authService.currentUser?.id ?? '',
                  );

                  await firestoreService.createProject(project);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  setDialogState(() => errorText = 'Error al crear: $e');
                }
              },
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerTile({
    required IconData icon,
    required String label,
    bool selected = false,
    bool isDestructive = false,
    required VoidCallback onTap,
  }) {
    final color = isDestructive ? _pink : (selected ? _cyan : _textMid);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: selected ? _cyan.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                if (selected)
                  Container(
                    width: 2,
                    height: 18,
                    color: _cyan,
                    margin: const EdgeInsets.only(right: 12),
                  )
                else
                  const SizedBox(width: 14),
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: GoogleFonts.exo2(
                    color: color,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: selected ? 0.5 : 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
