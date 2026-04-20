import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'projects_screen.dart';
import 'demo_screen.dart';

// ─── Design tokens (locales) ───────────────────────────────────────────────────
const _bg      = Color(0xFF060A0F);
const _cyan    = Color(0xFF00E5FF);
const _textHi  = Color(0xFFE8F4FF);
const _textMid = Color(0xFF6B9AAF);
// ──────────────────────────────────────────────────────────────────────────────

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;

  late AnimationController _entranceCtrl;
  late AnimationController _glowCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _fadeAnim = CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOutCubic));
    _glowAnim = Tween<double>(begin: 0.25, end: 0.6).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );

    _entranceCtrl.forward();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _entranceCtrl.dispose();
    _glowCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final authService = ref.read(authServiceProvider);
      final credential = await authService.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
      final user = credential.user!;
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.createOrUpdateUser(user.id, {
        'email': user.email,
        'last_login': DateTime.now().toIso8601String(),
      });
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ProjectsScreen()),
        );
      }
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_parseAuthError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _parseAuthError(String error) {
    if (error.contains('Invalid login credentials') ||
        error.contains('invalid_credentials')) {
      return 'Email o contraseña incorrectos.';
    } else if (error.contains('Email not confirmed')) {
      return 'Confirma tu email antes de ingresar.';
    } else if (error.contains('Too many requests')) {
      return 'Demasiados intentos. Intenta más tarde.';
    }
    return 'Error al iniciar sesión. Verifica tus credenciales.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // ── Fondo con grid y gradiente radial ─────────────────────────────
          Positioned.fill(child: CustomPaint(painter: _GridPainter())),
          Positioned(
            top: -120,
            left: -80,
            child: AnimatedBuilder(
              animation: _glowAnim,
              builder: (_, __) => Container(
                width: 480,
                height: 480,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _cyan.withValues(alpha: _glowAnim.value * 0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // ── Contenido ─────────────────────────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBrand(),
                          const SizedBox(height: 52),
                          _buildFormSection(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrand() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo con glow pulsante
        AnimatedBuilder(
          animation: _glowAnim,
          builder: (_, __) => Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF001828),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cyan.withValues(alpha: 0.8), width: 1),
              boxShadow: [
                BoxShadow(
                  color: _cyan.withValues(alpha: _glowAnim.value),
                  blurRadius: 28,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: const Icon(Icons.auto_awesome, size: 30, color: _cyan),
          ),
        ),
        const SizedBox(height: 24),
        // Marca
        Text(
          'REQAI',
          style: GoogleFonts.orbitron(
            color: _cyan,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: 6,
            shadows: [Shadow(color: _cyan.withValues(alpha: 0.5), blurRadius: 20)],
          ),
        ),
        const SizedBox(height: 6),
        // Separador con acento
        Row(
          children: [
            Container(width: 32, height: 1.5, color: _cyan),
            const SizedBox(width: 8),
            Text(
              'SISTEMA DE REQUISITOS INTELIGENTES',
              style: GoogleFonts.exo2(
                color: _textMid,
                fontSize: 9,
                letterSpacing: 2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFormSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Acceso',
          style: GoogleFonts.exo2(
            color: _textHi,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ingresa tus credenciales para continuar',
          style: GoogleFonts.exo2(color: _textMid, fontSize: 12),
        ),
        const SizedBox(height: 28),

        // Email
        _buildLabel('CORREO ELECTRÓNICO'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: GoogleFonts.exo2(color: _textHi, fontSize: 14),
          decoration: const InputDecoration(
            hintText: 'tu@email.com',
            hintStyle: TextStyle(color: Color(0xFF2A4050)),
            prefixIcon: Icon(Icons.alternate_email, size: 18),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Campo requerido';
            if (!v.contains('@')) return 'Email inválido';
            return null;
          },
        ),
        const SizedBox(height: 20),

        // Password
        _buildLabel('CONTRASEÑA'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _login(),
          style: GoogleFonts.exo2(color: _textHi, fontSize: 14),
          decoration: InputDecoration(
            hintText: '••••••••',
            hintStyle: const TextStyle(color: Color(0xFF2A4050)),
            prefixIcon: const Icon(Icons.lock_outline, size: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                size: 18,
                color: _textMid,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return 'Campo requerido';
            if (v.length < 6) return 'Mínimo 6 caracteres';
            return null;
          },
        ),
        const SizedBox(height: 32),

        // Botón principal con glow
        SizedBox(
          width: double.infinity,
          height: 52,
          child: AnimatedBuilder(
            animation: _glowAnim,
            builder: (_, child) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: _cyan.withValues(alpha: _glowAnim.value * 0.6),
                    blurRadius: 20,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: child!,
            ),
            child: FilledButton(
              onPressed: _loading ? null : _login,
              child: _loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black),
                    )
                  : const Text('INGRESAR'),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Botón secundario
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.play_circle_outline, size: 16),
            label: const Text('VER DEMO'),
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const DemoProjectsScreen()),
            ),
          ),
        ),

        const SizedBox(height: 40),
        // Footer
        Center(
          child: Text(
            'v1.0.0 — REQAI SYSTEM',
            style: GoogleFonts.exo2(
                color: _textMid.withValues(alpha: 0.4),
                fontSize: 9,
                letterSpacing: 2),
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.exo2(
        color: _textMid,
        fontSize: 9,
        letterSpacing: 2,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

// ─── Grid background painter ──────────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1A3040).withValues(alpha: 0.25)
      ..strokeWidth = 0.5;

    const step = 48.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Diagonal accent lines (top-left corner)
    final accentPaint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (int i = 0; i < 8; i++) {
      final offset = i * 32.0;
      canvas.drawLine(
        Offset(0, offset),
        Offset(offset, 0),
        accentPaint,
      );
    }

    // Corner brackets
    final bracketPaint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const br = 20.0; // bracket reach
    const bm = 24.0; // bracket margin

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(bm, bm + br)
        ..lineTo(bm, bm)
        ..lineTo(bm + br, bm),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - bm, size.height - bm - br)
        ..lineTo(size.width - bm, size.height - bm)
        ..lineTo(size.width - bm - br, size.height - bm),
      bracketPaint,
    );

    // Dot grid accent (bottom area)
    final dotPaint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    for (double x = step / 2; x < size.width; x += step) {
      for (double y = size.height * 0.75; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


