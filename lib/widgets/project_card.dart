import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/project.dart';
import 'status_badge.dart';

const _cyan   = Color(0xFF00E5FF);
const _surface = Color(0xFF0C1218);
const _border  = Color(0xFF1A3040);
const _textHi  = Color(0xFFE8F4FF);
const _textMid = Color(0xFF6B9AAF);
const _textLo  = Color(0xFF243040);

class ProjectCard extends StatefulWidget {
  final Project project;
  final VoidCallback onTap;
  final int index;

  const ProjectCard({
    super.key,
    required this.project,
    required this.onTap,
    this.index = 0,
  });

  @override
  State<ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<ProjectCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _hoverCtrl;
  late Animation<double> _hoverAnim;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _hoverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _hoverAnim = CurvedAnimation(parent: _hoverCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _hoverCtrl.dispose();
    super.dispose();
  }

  void _onHover(bool h) {
    setState(() => _hovered = h);
    h ? _hoverCtrl.forward() : _hoverCtrl.reverse();
  }

  Color get _statusColor {
    return switch (widget.project.status) {
      'completado' => const Color(0xFF00F5A0),
      'en_progreso' => _cyan,
      'error'       => const Color(0xFFFF2D78),
      _             => const Color(0xFFFFD700),
    };
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy', 'es');

    return AnimatedBuilder(
      animation: _hoverAnim,
      builder: (_, child) => Transform.translate(
        offset: Offset(_hoverAnim.value * 3, 0),
        child: child,
      ),
      child: MouseRegion(
        onEnter: (_) => _onHover(true),
        onExit: (_) => _onHover(false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: _hovered
                  ? const Color(0xFF0F1A24)
                  : _surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hovered ? _statusColor.withValues(alpha: 0.5) : _border,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: _statusColor.withValues(alpha: 0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  // Barra lateral de color de estado
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 3,
                    height: 80,
                    color: _hovered
                        ? _statusColor
                        : _statusColor.withValues(alpha: 0.4),
                  ),
                  // Contenido
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          // Número de índice
                          SizedBox(
                            width: 32,
                            child: Text(
                              (widget.index + 1).toString().padLeft(2, '0'),
                              style: GoogleFonts.orbitron(
                                color: _textLo,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // Contenido principal
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.project.nombre,
                                  style: GoogleFonts.exo2(
                                    color: _textHi,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  widget.project.cliente.toUpperCase(),
                                  style: GoogleFonts.exo2(
                                    color: _textMid,
                                    fontSize: 10,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined,
                                        size: 11, color: _textLo),
                                    const SizedBox(width: 4),
                                    Text(
                                      dateFormat.format(widget.project.fecha),
                                      style: GoogleFonts.exo2(
                                        color: _textLo,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    StatusBadge(status: widget.project.status),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Flecha
                          AnimatedOpacity(
                            opacity: _hovered ? 1 : 0.3,
                            duration: const Duration(milliseconds: 180),
                            child: Icon(
                              Icons.arrow_forward_ios,
                              size: 13,
                              color: _hovered ? _statusColor : _textMid,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
