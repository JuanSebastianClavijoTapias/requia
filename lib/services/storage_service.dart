import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../models/requirements.dart';

final storageServiceProvider =
    Provider<StorageService>((ref) => StorageService());

class StorageService {
  SupabaseClient get _client => Supabase.instance.client;

  static const _bucket = 'recordings';

  /// Sube el archivo de audio a Supabase Storage.
  /// Retorna la URL pública de descarga.
  Future<String> uploadAudio({
    required File audioFile,
    required String projectId,
    required String meetingId,
    void Function(double progress)? onProgress,
  }) async {
    final path = 'audios/$projectId/$meetingId/audio.m4a';
    final bytes = await audioFile.readAsBytes();

    onProgress?.call(0.1);

    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'audio/m4a',
            upsert: true,
          ),
        );

    onProgress?.call(1.0);

    return _client.storage.from(_bucket).getPublicUrl(path);
  }

  /// Elimina el audio de Supabase Storage.
  Future<void> deleteAudio(String projectId, String meetingId) async {
    final path = 'audios/$projectId/$meetingId/audio.m4a';
    await _client.storage.from(_bucket).remove([path]);
  }

  /// Genera un archivo .txt con los requisitos y lo guarda localmente.
  Future<String> downloadDocx(
      String projectId, String meetingId, Requirements req) async {
    final dir = await getApplicationDocumentsDirectory();
    final filePath = '${dir.path}/requisitos_$meetingId.txt';

    final buf = StringBuffer();
    buf.writeln('DOCUMENTO DE REQUISITOS — ReqAI');
    buf.writeln('=' * 60);
    buf.writeln();
    buf.writeln('RESUMEN EJECUTIVO');
    buf.writeln('-' * 40);
    buf.writeln(req.resumen);
    buf.writeln();

    if (req.problemasIdentificados.isNotEmpty) {
      buf.writeln('PROBLEMAS IDENTIFICADOS');
      buf.writeln('-' * 40);
      for (final p in req.problemasIdentificados) {
        buf.writeln('• $p');
      }
      buf.writeln();
    }

    if (req.usuariosDelSistema.isNotEmpty) {
      buf.writeln('USUARIOS DEL SISTEMA');
      buf.writeln('-' * 40);
      for (final u in req.usuariosDelSistema) {
        buf.writeln('• $u');
      }
      buf.writeln();
    }

    if (req.requisitosFuncionales.isNotEmpty) {
      buf.writeln('REQUISITOS FUNCIONALES');
      buf.writeln('-' * 40);
      for (final r in req.requisitosFuncionales) {
        buf.writeln('[${r.id}] Prioridad: ${r.prioridad}');
        buf.writeln('  ${r.descripcion}');
        buf.writeln();
      }
    }

    if (req.requisitosNoFuncionales.isNotEmpty) {
      buf.writeln('REQUISITOS NO FUNCIONALES');
      buf.writeln('-' * 40);
      for (final r in req.requisitosNoFuncionales) {
        buf.writeln('[${r.id}] Prioridad: ${r.prioridad}');
        buf.writeln('  ${r.descripcion}');
        buf.writeln();
      }
    }

    if (req.historiasDeUsuario.isNotEmpty) {
      buf.writeln('HISTORIAS DE USUARIO');
      buf.writeln('-' * 40);
      for (final h in req.historiasDeUsuario) {
        buf.writeln('[${h.id}] Como ${h.como}, quiero ${h.quiero}, para ${h.para}');
      }
      buf.writeln();
    }

    if (req.casosDeUso.isNotEmpty) {
      buf.writeln('CASOS DE USO');
      buf.writeln('-' * 40);
      for (final c in req.casosDeUso) {
        buf.writeln('[${c.id}] ${c.nombre} — Actor: ${c.actor}');
        for (final paso in c.flujoPrincipal) {
          buf.writeln('  → $paso');
        }
        buf.writeln();
      }
    }

    if (req.restricciones.isNotEmpty) {
      buf.writeln('RESTRICCIONES');
      buf.writeln('-' * 40);
      for (final r in req.restricciones) {
        buf.writeln('• $r');
      }
      buf.writeln();
    }

    if (req.proximosPasos.isNotEmpty) {
      buf.writeln('PRÓXIMOS PASOS');
      buf.writeln('-' * 40);
      for (final p in req.proximosPasos) {
        buf.writeln('• $p');
      }
    }

    await File(filePath).writeAsString(buf.toString());
    return filePath;
  }
}
