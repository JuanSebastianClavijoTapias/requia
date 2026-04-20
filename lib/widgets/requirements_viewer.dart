import 'package:flutter/material.dart';
import '../models/requirements.dart';

class RequirementsViewer extends StatelessWidget {
  final Requirements requirements;

  const RequirementsViewer({super.key, required this.requirements});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Resumen
          _SectionCard(
            title: 'Resumen ejecutivo',
            icon: Icons.summarize,
            child: Text(
              requirements.resumen,
              style: const TextStyle(height: 1.5),
            ),
          ),

          // Problemas identificados
          _SectionCard(
            title: 'Problemas identificados',
            icon: Icons.warning_amber,
            child: Column(
              children: requirements.problemasIdentificados
                  .map((p) => _BulletItem(text: p))
                  .toList(),
            ),
          ),

          // Usuarios del sistema
          _SectionCard(
            title: 'Usuarios del sistema',
            icon: Icons.people,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: requirements.usuariosDelSistema
                  .map((u) => Chip(label: Text(u)))
                  .toList(),
            ),
          ),

          // Requisitos funcionales
          _SectionCard(
            title: 'Requisitos funcionales',
            icon: Icons.check_circle_outline,
            child: Column(
              children: requirements.requisitosFuncionales
                  .map((r) => _RequisitoTile(
                        id: r.id,
                        descripcion: r.descripcion,
                        prioridad: r.prioridad,
                      ))
                  .toList(),
            ),
          ),

          // Requisitos no funcionales
          _SectionCard(
            title: 'Requisitos no funcionales',
            icon: Icons.settings,
            child: Column(
              children: requirements.requisitosNoFuncionales
                  .map((r) => _RequisitoTile(
                        id: r.id,
                        descripcion: r.descripcion,
                        prioridad: r.prioridad,
                      ))
                  .toList(),
            ),
          ),

          // Historias de usuario
          _SectionCard(
            title: 'Historias de usuario',
            icon: Icons.person_pin,
            child: Column(
              children: requirements.historiasDeUsuario
                  .map((h) => _HistoriaTile(historia: h))
                  .toList(),
            ),
          ),

          // Casos de uso
          _SectionCard(
            title: 'Casos de uso',
            icon: Icons.account_tree,
            child: Column(
              children: requirements.casosDeUso
                  .map((c) => _CasoDeUsoTile(caso: c))
                  .toList(),
            ),
          ),

          // Restricciones
          if (requirements.restricciones.isNotEmpty)
            _SectionCard(
              title: 'Restricciones',
              icon: Icons.block,
              child: Column(
                children: requirements.restricciones
                    .map((r) => _BulletItem(text: r))
                    .toList(),
              ),
            ),

          // Supuestos
          if (requirements.supuestos.isNotEmpty)
            _SectionCard(
              title: 'Supuestos',
              icon: Icons.lightbulb_outline,
              child: Column(
                children: requirements.supuestos
                    .map((s) => _BulletItem(text: s))
                    .toList(),
              ),
            ),

          // Próximos pasos
          if (requirements.proximosPasos.isNotEmpty)
            _SectionCard(
              title: 'Próximos pasos',
              icon: Icons.arrow_forward,
              child: Column(
                children: requirements.proximosPasos
                    .asMap()
                    .entries
                    .map((e) => _BulletItem(
                        text: '${e.key + 1}. ${e.value}'))
                    .toList(),
              ),
            ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        initiallyExpanded: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _BulletItem extends StatelessWidget {
  final String text;

  const _BulletItem({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 6),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _RequisitoTile extends StatelessWidget {
  final String id;
  final String descripcion;
  final String prioridad;

  const _RequisitoTile({
    required this.id,
    required this.descripcion,
    required this.prioridad,
  });

  @override
  Widget build(BuildContext context) {
    final prioridadColor = switch (prioridad.toLowerCase()) {
      'alta' => Colors.red,
      'media' => Colors.orange,
      'baja' => Colors.green,
      _ => Colors.grey,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              id,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(descripcion)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: prioridadColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              prioridad,
              style: TextStyle(
                fontSize: 11,
                color: prioridadColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoriaTile extends StatelessWidget {
  final HistoriaDeUsuario historia;

  const _HistoriaTile({required this.historia});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              historia.id,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            RichText(
              text: TextSpan(
                style: DefaultTextStyle.of(context).style,
                children: [
                  const TextSpan(
                      text: 'Como ',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: '${historia.como}, '),
                  const TextSpan(
                      text: 'quiero ',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: '${historia.quiero}, '),
                  const TextSpan(
                      text: 'para ',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: '${historia.para}.'),
                ],
              ),
            ),
            if (historia.criteriosAceptacion.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Criterios de aceptación:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              ...historia.criteriosAceptacion
                  .map((c) => _BulletItem(text: c)),
            ],
          ],
        ),
      ),
    );
  }
}

class _CasoDeUsoTile extends StatelessWidget {
  final CasoDeUso caso;

  const _CasoDeUsoTile({required this.caso});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  caso.id,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    caso.nombre,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Actor: ${caso.actor}',
                style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 8),
            const Text('Flujo principal:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ...caso.flujoPrincipal.asMap().entries.map(
                  (e) => _BulletItem(text: '${e.key + 1}. ${e.value}'),
                ),
            if (caso.flujoAlternativo.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Flujo alternativo:',
                  style:
                      TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ...caso.flujoAlternativo.map((f) => _BulletItem(text: f)),
            ],
          ],
        ),
      ),
    );
  }
}
