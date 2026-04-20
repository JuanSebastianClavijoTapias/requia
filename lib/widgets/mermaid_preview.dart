import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Design tokens ─────────────────────────────────────────────────────────────
const _bg      = Color(0xFF060A0F);
const _surface = Color(0xFF0C1218);
const _surface2 = Color(0xFF111A24);
const _border  = Color(0xFF1A3040);
const _cyan    = Color(0xFF00E5FF);
const _pink    = Color(0xFFFF2D78);
const _green   = Color(0xFF00F5A0);
const _textHi  = Color(0xFFE8F4FF);
const _textMid = Color(0xFF6B9AAF);
// ───────────────────────────────────────────────────────────────────────────────

class MermaidPreview extends StatefulWidget {
  final String mermaidCode;

  const MermaidPreview({super.key, required this.mermaidCode});

  @override
  State<MermaidPreview> createState() => _MermaidPreviewState();
}

class _MermaidPreviewState extends State<MermaidPreview> {
  bool _copied = false;

  bool get _hasCode =>
      widget.mermaidCode.trim().isNotEmpty &&
      widget.mermaidCode.trim() != '';

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.mermaidCode));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  Future<void> _openInBrowser() async {
    // Encode the mermaid code for mermaid.live
    final encoded = base64Url.encode(utf8.encode(
      '{"code":${jsonEncode(widget.mermaidCode)},"mermaid":{"theme":"dark"}}',
    ));
    final url = 'https://mermaid.live/edit#base64:$encoded';
    if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', url], runInShell: false);
    } else if (Platform.isMacOS) {
      await Process.run('open', [url]);
    } else {
      await Process.run('xdg-open', [url]);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasCode) {
      return _EmptyDiagramState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Action bar ──
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: _surface2,
            border: Border(bottom: BorderSide(color: _border, width: 0.5)),
          ),
          child: Row(
            children: [
              // Mermaid badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: _cyan.withValues(alpha: 0.3), width: 0.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _cyan,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'MERMAID.JS',
                      style: GoogleFonts.orbitron(
                          color: _cyan,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Copy button
              _ActionButton(
                icon: _copied ? Icons.check : Icons.copy_outlined,
                label: _copied ? 'Copiado' : 'Copiar código',
                color: _copied ? _green : _textMid,
                onTap: _copyCode,
              ),
              const SizedBox(width: 8),
              // Open in browser
              _ActionButton(
                icon: Icons.open_in_new,
                label: 'Mermaid Live',
                color: _cyan,
                onTap: _openInBrowser,
              ),
            ],
          ),
        ),

        // ── Code block ──
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: _cyan.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: _cyan.withValues(alpha: 0.2), width: 0.5),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 15, color: _cyan.withValues(alpha: 0.7)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pulsa "Mermaid Live" para ver el diagrama renderizado en el navegador. '
                          'Copia el código para pegarlo en Notion, GitHub o cualquier editor Markdown.',
                          style: GoogleFonts.exo2(
                              color: _textMid, fontSize: 11, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),

                // Code container
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _border, width: 0.5),
                  ),
                  child: SelectableText(
                    widget.mermaidCode,
                    style: GoogleFonts.sourceCodePro(
                      color: _cyan,
                      fontSize: 13,
                      height: 1.7,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Node legend
                _NodeLegend(code: widget.mermaidCode),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Sub-widgets ──────────────────────────────────────────────────────────────

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
          border:
              Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.exo2(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyDiagramState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schema_outlined,
              size: 64, color: _border),
          const SizedBox(height: 20),
          Text(
            'DIAGRAMA NO DISPONIBLE',
            style: GoogleFonts.orbitron(
                color: _textMid,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 2),
          ),
          const SizedBox(height: 10),
          Text(
            'El diagrama se genera en las nuevas reuniones.\nProcesa una nueva grabación para verlo aquí.',
            style: GoogleFonts.exo2(
                color: _textMid.withValues(alpha: 0.6),
                fontSize: 12,
                height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Extracts and shows a simple text summary of the node count
class _NodeLegend extends StatelessWidget {
  final String code;
  const _NodeLegend({required this.code});

  @override
  Widget build(BuildContext context) {
    // Count nodes: lines with --> or --
    final arrows = RegExp(r'-->|--\|?').allMatches(code).length;
    final isSequence =
        code.trimLeft().startsWith('sequenceDiagram');
    final isGraph =
        code.trimLeft().startsWith('graph') || code.trimLeft().startsWith('flowchart');

    String type = 'Diagrama Mermaid';
    if (isSequence) type = 'Diagrama de secuencia';
    if (isGraph) type = 'Diagrama de flujo';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _surface2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Row(
        children: [
          Icon(Icons.analytics_outlined,
              size: 14, color: _textMid.withValues(alpha: 0.6)),
          const SizedBox(width: 8),
          Text(
            type,
            style: GoogleFonts.exo2(color: _textMid, fontSize: 11),
          ),
          const Spacer(),
          _LegendChip(label: '$arrows conexiones', color: _pink),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Text(
        label,
        style:
            GoogleFonts.exo2(color: color, fontSize: 10),
      ),
    );
  }
}
