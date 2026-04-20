import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/project.dart';
import '../models/requirements.dart';
import '../services/ai_service.dart';
import '../services/firestore_service.dart';

class MockupScreen extends ConsumerStatefulWidget {
  final Project project;

  const MockupScreen({super.key, required this.project});

  @override
  ConsumerState<MockupScreen> createState() => _MockupScreenState();
}

class _MockupScreenState extends ConsumerState<MockupScreen>
    with SingleTickerProviderStateMixin {
  ProjectMockup? _mockup;
  bool _loading = false;
  String? _error;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _generateMockup() async {
    setState(() {
      _loading = true;
      _error = null;
      _mockup = null;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final aiService = ref.read(aiServiceProvider);

      // Obtener requisitos del proyecto si existen
      final Requirements? reqs = await firestoreService
          .getRequirements(widget.project.id, '');

      final reqList = <String>[];
      if (reqs != null) {
        reqList.addAll(
            reqs.requisitosFuncionales.map((r) => r.descripcion));
        reqList.addAll(
            reqs.historiasDeUsuario.map((h) => 'Como ${h.como}, quiero ${h.quiero}'));
      }

      if (reqList.isEmpty) {
        reqList.addAll([
          'Sistema de gestión para ${widget.project.cliente}',
          'Módulo de usuarios y autenticación',
          'Panel de control y estadísticas',
          'Gestión de datos principal',
          'Reportes y exportación',
        ]);
      }

      final mockup = await aiService.generateMockup(
        projectName: widget.project.nombre,
        clientName: widget.project.cliente,
        requirements: reqList,
      );

      setState(() {
        _mockup = mockup;
        _loading = false;
      });
      _animController.forward(from: 0);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080C10),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080C10),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Maquetación IA',
                style: TextStyle(
                    color: Color(0xFF00CFFF),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5)),
            Text(widget.project.nombre,
                style: const TextStyle(
                    color: Color(0xFF8BBFD4), fontSize: 12)),
          ],
        ),
        actions: [
          if (_mockup != null)
            IconButton(
              icon: const Icon(Icons.refresh, color: Color(0xFF00CFFF)),
              tooltip: 'Regenerar',
              onPressed: _loading ? null : _generateMockup,
            ),
        ],
      ),
      body: _loading
          ? _buildLoading()
          : _mockup == null
              ? _buildEmpty()
              : _buildMockup(),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              color: const Color(0xFF00CFFF),
              strokeWidth: 2,
              backgroundColor: const Color(0xFF1E3A4A),
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'Generando maquetación...',
            style: TextStyle(
                color: Color(0xFF00CFFF),
                fontSize: 16,
                letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          const Text(
            'La IA está analizando los requisitos del proyecto',
            style: TextStyle(color: Color(0xFF8BBFD4), fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFF0D1620),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF1E3A4A)),
              ),
              child: const Icon(
                Icons.auto_awesome,
                size: 48,
                color: Color(0xFF00CFFF),
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Maquetación con IA',
              style: TextStyle(
                color: Color(0xFFE0F4FF),
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'La IA analizará los requisitos de tu proyecto y generará una maquetación conceptual con pantallas, colores, flujo de navegación y tecnologías recomendadas.',
              style: TextStyle(color: Color(0xFF8BBFD4), fontSize: 14, height: 1.6),
              textAlign: TextAlign.center,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A0A0A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFF4D6A).withOpacity(0.4)),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFFF4D6A), fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _generateMockup,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Generar maquetación'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF00CFFF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  textStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockup() {
    final m = _mockup!;
    return FadeTransition(
      opacity: _fadeAnim,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header del sistema ──────────────────────────────────────────
            _buildSystemHeader(m),
            const SizedBox(height: 20),

            // ── Paleta de colores ───────────────────────────────────────────
            _buildSection('Paleta de colores', Icons.palette_outlined,
                _buildColorPalette(m.paleta)),
            const SizedBox(height: 16),

            // ── Complejidad y estimación ────────────────────────────────────
            _buildSection(
                'Estimación del proyecto',
                Icons.schedule_outlined,
                _buildEstimation(m)),
            const SizedBox(height: 16),

            // ── Pantallas ───────────────────────────────────────────────────
            _buildSection('Pantallas del sistema', Icons.smartphone_outlined,
                _buildScreens(m.pantallas)),
            const SizedBox(height: 16),

            // ── Flujo principal ─────────────────────────────────────────────
            _buildSection('Flujo principal de uso', Icons.alt_route_outlined,
                _buildFlow(m.flujoPrincipal)),
            const SizedBox(height: 16),

            // ── Tecnologías ─────────────────────────────────────────────────
            _buildSection('Tecnologías sugeridas', Icons.code_outlined,
                _buildTechs(m.tecnologiasSugeridas)),
            const SizedBox(height: 16),

            // ── Navegación ──────────────────────────────────────────────────
            _buildSection('Navegación', Icons.account_tree_outlined,
                _buildTextCard(m.navegacion)),
            const SizedBox(height: 16),

            // ── Notas ───────────────────────────────────────────────────────
            if (m.notasDiseno.isNotEmpty)
              _buildSection('Notas de diseño', Icons.lightbulb_outline,
                  _buildTextCard(m.notasDiseno)),

            const SizedBox(height: 24),
            _buildRegenerateButton(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSystemHeader(ProjectMockup m) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF002233), Color(0xFF0D1620)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF00CFFF).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF00CFFF).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: const Color(0xFF00CFFF).withOpacity(0.4)),
                ),
                child: Text(
                  m.tipoApp.toUpperCase(),
                  style: const TextStyle(
                      color: Color(0xFF00CFFF),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5),
                ),
              ),
              const Spacer(),
              const Icon(Icons.auto_awesome,
                  color: Color(0xFF00CFFF), size: 20),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            m.nombreSistema,
            style: const TextStyle(
              color: Color(0xFFE0F4FF),
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            m.descripcionGeneral,
            style: const TextStyle(
                color: Color(0xFF8BBFD4), fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildColorPalette(MockupColors paleta) {
    final colors = [
      ('Primario', paleta.primario),
      ('Secundario', paleta.secundario),
      ('Fondo', paleta.fondo),
      ('Texto', paleta.texto),
      ('Acento', paleta.acento),
    ];

    return Row(
      children: colors
          .map((c) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: _parseColor(c.$2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.1)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(c.$1,
                          style: const TextStyle(
                              color: Color(0xFF8BBFD4), fontSize: 10),
                          textAlign: TextAlign.center),
                      Text(c.$2,
                          style: const TextStyle(
                              color: Color(0xFF1E3A4A), fontSize: 9),
                          textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildEstimation(ProjectMockup m) {
    final complejidadColor = switch (m.complejidad) {
      'Baja' => const Color(0xFF00FF88),
      'Media' => const Color(0xFFFFD700),
      'Alta' => const Color(0xFFFF8C00),
      _ => const Color(0xFFFF4D6A),
    };

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            '${m.estimacionSemanas}',
            'semanas estimadas',
            Icons.calendar_today_outlined,
            const Color(0xFF00CFFF),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            m.complejidad,
            'complejidad',
            Icons.bar_chart,
            complejidadColor,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String value, String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1620),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: Color(0xFF8BBFD4), fontSize: 12),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildScreens(List<ScreenSpec> screens) {
    return Column(
      children: screens
          .asMap()
          .entries
          .map((entry) => _buildScreenCard(entry.value, entry.key))
          .toList(),
    );
  }

  Widget _buildScreenCard(ScreenSpec screen, int index) {
    final icon = _getIcon(screen.icono);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1620),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E3A4A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF002233),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: const Color(0xFF00CFFF).withOpacity(0.3)),
            ),
            child: Icon(icon, color: const Color(0xFF00CFFF), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00CFFF).withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                              color: Color(0xFF00CFFF),
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        screen.nombre,
                        style: const TextStyle(
                            color: Color(0xFFE0F4FF),
                            fontSize: 14,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  screen.descripcion,
                  style: const TextStyle(
                      color: Color(0xFF8BBFD4),
                      fontSize: 12,
                      height: 1.4),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: screen.componentes
                      .map((c) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF080C10),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: const Color(0xFF1E3A4A)),
                            ),
                            child: Text(c,
                                style: const TextStyle(
                                    color: Color(0xFF8BBFD4),
                                    fontSize: 11)),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlow(List<String> steps) {
    return Column(
      children: steps.asMap().entries.map((entry) {
        final isLast = entry.key == steps.length - 1;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFF002233),
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(
                        BorderSide(color: Color(0xFF00CFFF), width: 1.5)),
                  ),
                  child: Center(
                    child: Text(
                      '${entry.key + 1}',
                      style: const TextStyle(
                          color: Color(0xFF00CFFF),
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 1.5,
                    height: 28,
                    color: const Color(0xFF1E3A4A),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  entry.value,
                  style: const TextStyle(
                      color: Color(0xFFE0F4FF),
                      fontSize: 13,
                      height: 1.5),
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildTechs(List<String> techs) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: techs
          .map((t) => Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF002233),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: const Color(0xFF00CFFF).withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_outline,
                        color: Color(0xFF00CFFF), size: 14),
                    const SizedBox(width: 6),
                    Text(t,
                        style: const TextStyle(
                            color: Color(0xFFE0F4FF), fontSize: 13)),
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _buildTextCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1620),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1E3A4A)),
      ),
      child: Text(
        text,
        style: const TextStyle(
            color: Color(0xFF8BBFD4), fontSize: 13, height: 1.6),
      ),
    );
  }

  Widget _buildSection(
      String title, IconData icon, Widget content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF00CFFF), size: 18),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFE0F4FF),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        content,
      ],
    );
  }

  Widget _buildRegenerateButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _generateMockup,
        icon: const Icon(Icons.refresh, color: Color(0xFF00CFFF)),
        label: const Text('Regenerar maquetación',
            style: TextStyle(color: Color(0xFF00CFFF))),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFF00CFFF), width: 1),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Color _parseColor(String hex) {
    try {
      return Color(
          int.parse(hex.replaceAll('#', '0xFF')));
    } catch (_) {
      return const Color(0xFF00CFFF);
    }
  }

  IconData _getIcon(String name) {
    return switch (name) {
      'home' => Icons.home_outlined,
      'search' => Icons.search,
      'person' => Icons.person_outline,
      'settings' => Icons.settings_outlined,
      'dashboard' => Icons.dashboard_outlined,
      'list' => Icons.list_alt_outlined,
      'add' => Icons.add_circle_outline,
      'chart_bar' => Icons.bar_chart,
      'lock' => Icons.lock_outline,
      'notifications' => Icons.notifications_outlined,
      _ => Icons.web_asset_outlined,
    };
  }
}
