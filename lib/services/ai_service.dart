import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Lista de modelos: si uno da 429 o falla, se prueba el siguiente
const List<String> _openRouterModels = [
  'google/gemma-4-31b-it:free',
  'meta-llama/llama-4-scout:free',
  'mistralai/mistral-7b-instruct:free',
];
// ─── Groq — Whisper STT ────────────────────────────────────────────────────────
const String _groqSttUrl  = 'https://api.groq.com/openai/v1/audio/transcriptions';
// ──────────────────────────────────────────────────────────────────────────────

final aiServiceProvider = Provider<AiService>((ref) => AiService());

String _requireEnv(String key) {
  final value = dotenv.env[key];
  if (value == null || value.isEmpty) {
    throw StateError('Falta $key en .env');
  }
  return value;
}

class AiService {
  final String _openRouterApiKey = _requireEnv('OPENROUTER_API_KEY');
  final String _groqApiKey = _requireEnv('GROQ_API_KEY');
  final String _openRouterUrl =
      dotenv.env['OPENROUTER_BASE_URL'] ?? 'https://openrouter.ai/api/v1/';

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 60),
  )) {
    _dio.options.baseUrl = _openRouterUrl;
    _dio.options.headers = {
      'Authorization': 'Bearer $_openRouterApiKey',
      'Content-Type': 'application/json',
      'HTTP-Referer': dotenv.env['OPENROUTER_HTTP_REFERER'] ?? 'https://reqai.app',
      'X-Title': dotenv.env['OPENROUTER_X_TITLE'] ?? 'ReqAI',
    };
  }

  Future<String> _complete(String prompt, {int retries = 3}) async {
    for (final model in _openRouterModels) {
      for (int attempt = 0; attempt < retries; attempt++) {
        try {
          final response = await _dio.post<Map<String, dynamic>>(
            'chat/completions',
            data: {
              'model': model,
              'messages': [
                {'role': 'user', 'content': prompt}
              ],
              'temperature': 0.3,
            },
          );
          final choices = response.data?['choices'] as List?;
          return (choices?.first?['message']?['content'] as String?) ?? '';
        } on DioException catch (e) {
          final statusCode = e.response?.statusCode;
          // 429 = rate limit → esperar y reintentar con el mismo modelo
          if (statusCode == 429) {
            if (attempt < retries - 1) {
              final waitSeconds = (attempt + 1) * 20; // 20s, 40s, 60s
              await Future.delayed(Duration(seconds: waitSeconds));
              continue;
            }
            // Agotamos reintentos con este modelo → probar el siguiente
            break;
          }
          // Error distinto de rate limit → propagar
          rethrow;
        }
      }
    }
    throw Exception(
      'Límite de peticiones alcanzado en todos los modelos. '
      'Espera 1 minuto e inténtalo de nuevo.',
    );
  }

  static String _cleanJson(String raw) => raw
      .replaceAll('```json', '')
      .replaceAll('```', '')
      .trim();

  // ─── TRANSCRIPCIÓN CON GROQ WHISPER ────────────────────────────────────────
  Future<String> transcribeAudio(String audioFilePath) async {
    final groqDio = Dio(BaseOptions(
      headers: {'Authorization': 'Bearer $_groqApiKey'},
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
    ));

    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        audioFilePath,
        filename: audioFilePath.split(Platform.pathSeparator).last,
      ),
      'model': 'whisper-large-v3',
      'language': 'es',
      'response_format': 'text',
    });

    final response = await groqDio.post<dynamic>(
      _groqSttUrl,
      data: formData,
    );

    final result = response.data;
    if (result is String) return result.trim();
    return (result['text'] as String? ?? '').trim();
  }

  // ─── EXTRAER REQUISITOS DE UNA TRANSCRIPCIÓN ──────────────────────────────
  Future<Map<String, dynamic>> extractRequirements(
      String transcription) async {
    final prompt = '''
Analiza la siguiente transcripción de una reunión de software y extrae los requisitos del sistema.
Devuelve ÚNICAMENTE un JSON válido con esta estructura exacta, sin markdown ni explicaciones:

{
  "resumen": "Resumen ejecutivo de la reunión en 2-3 oraciones",
  "problemas_identificados": ["problema 1", "problema 2"],
  "usuarios_del_sistema": ["tipo de usuario 1", "tipo de usuario 2"],
  "requisitos_funcionales": [
    {"id": "RF001", "nombre": "Nombre del requisito", "descripcion": "Descripción detallada", "prioridad": "Alta"}
  ],
  "requisitos_no_funcionales": [
    {"id": "RNF001", "nombre": "Nombre", "descripcion": "Descripción", "categoria": "Rendimiento"}
  ],
  "historias_de_usuario": [
    {"id": "HU001", "como": "tipo de usuario", "quiero": "funcionalidad", "para": "beneficio"}
  ],
  "casos_de_uso": [
    {"id": "CU001", "nombre": "Nombre", "actor": "Actor principal", "descripcion": "Descripción breve"}
  ],
  "restricciones": ["restricción 1"],
  "supuestos": ["supuesto 1"],
  "proximos_pasos": ["paso 1", "paso 2"],
  "mermaid_flow": "graph TD\n  A[Usuario] --> B[Sistema]\n  B --> C[Base de datos]"
}

IMPORTANT: The "mermaid_flow" field MUST be a valid Mermaid.js diagram (graph TD or sequenceDiagram) that represents the main system flow discussed in the meeting. Use ONLY valid Mermaid.js syntax. The diagram should capture the key actors, processes, and decisions. Keep node labels short (max 5 words). Do not use special characters like parentheses inside node labels.

TRANSCRIPCIÓN:
$transcription
''';

    final text = await _complete(prompt);
    return jsonDecode(_cleanJson(text)) as Map<String, dynamic>;
  }

  // ─── GENERAR MAQUETACIÓN DEL PROYECTO ─────────────────────────────────────
  Future<ProjectMockup> generateMockup({
    required String projectName,
    required String clientName,
    required List<String> requirements,
  }) async {
    final reqList = requirements.take(10).join('\n- ');

    final prompt = '''
Eres un experto en diseño de software y UX. Basándote en el siguiente proyecto de software, genera una maquetación conceptual detallada.

PROYECTO: $projectName
CLIENTE: $clientName
REQUISITOS PRINCIPALES:
- $reqList

Devuelve ÚNICAMENTE un JSON válido con esta estructura exacta, sin markdown ni explicaciones adicionales:

{
  "nombre_sistema": "Nombre del sistema propuesto",
  "descripcion_general": "Descripción de 2-3 oraciones del sistema",
  "paleta_colores": {
    "primario": "#HEX_COLOR",
    "secundario": "#HEX_COLOR",
    "fondo": "#HEX_COLOR",
    "texto": "#HEX_COLOR",
    "acento": "#HEX_COLOR"
  },
  "tipo_app": "web | movil | desktop | hibrida",
  "pantallas": [
    {
      "nombre": "Nombre de la pantalla",
      "descripcion": "Qué hace esta pantalla",
      "componentes": ["componente 1", "componente 2", "componente 3"],
      "icono": "home | search | person | settings | dashboard | list | add | chart_bar | lock | notifications"
    }
  ],
  "navegacion": "Describe cómo se navega entre pantallas",
  "flujo_principal": ["Paso 1 del flujo", "Paso 2", "Paso 3"],
  "tecnologias_sugeridas": ["tecnología 1", "tecnología 2"],
  "estimacion_semanas": 12,
  "complejidad": "Baja | Media | Alta | Muy Alta",
  "notas_diseno": "Observaciones importantes sobre el diseño"
}
''';

    final text = await _complete(prompt);
    final json = jsonDecode(_cleanJson(text)) as Map<String, dynamic>;
    return ProjectMockup.fromJson(json);
  }

  // ─── CHAT CON EL PROYECTO ──────────────────────────────────────────────────
  Future<String> chatAboutProject({
    required String projectContext,
    required String userMessage,
  }) async {
    final prompt = '''
Eres un analista de software experto. Tienes el siguiente contexto del proyecto:

$projectContext

El usuario pregunta: $userMessage

Responde de forma concisa y útil, en español. Si la pregunta es sobre requisitos, sé específico y técnico.
''';

    return await _complete(prompt);
  }
}

// ─── MODELO DE MAQUETACIÓN ────────────────────────────────────────────────────

class ProjectMockup {
  final String nombreSistema;
  final String descripcionGeneral;
  final MockupColors paleta;
  final String tipoApp;
  final List<ScreenSpec> pantallas;
  final String navegacion;
  final List<String> flujoPrincipal;
  final List<String> tecnologiasSugeridas;
  final int estimacionSemanas;
  final String complejidad;
  final String notasDiseno;

  ProjectMockup({
    required this.nombreSistema,
    required this.descripcionGeneral,
    required this.paleta,
    required this.tipoApp,
    required this.pantallas,
    required this.navegacion,
    required this.flujoPrincipal,
    required this.tecnologiasSugeridas,
    required this.estimacionSemanas,
    required this.complejidad,
    required this.notasDiseno,
  });

  factory ProjectMockup.fromJson(Map<String, dynamic> json) {
    return ProjectMockup(
      nombreSistema: json['nombre_sistema'] as String? ?? '',
      descripcionGeneral: json['descripcion_general'] as String? ?? '',
      paleta: MockupColors.fromJson(
          json['paleta_colores'] as Map<String, dynamic>? ?? {}),
      tipoApp: json['tipo_app'] as String? ?? 'web',
      pantallas: (json['pantallas'] as List? ?? [])
          .map((e) => ScreenSpec.fromJson(e as Map<String, dynamic>))
          .toList(),
      navegacion: json['navegacion'] as String? ?? '',
      flujoPrincipal: List<String>.from(json['flujo_principal'] ?? []),
      tecnologiasSugeridas:
          List<String>.from(json['tecnologias_sugeridas'] ?? []),
      estimacionSemanas: json['estimacion_semanas'] as int? ?? 12,
      complejidad: json['complejidad'] as String? ?? 'Media',
      notasDiseno: json['notas_diseno'] as String? ?? '',
    );
  }
}

class MockupColors {
  final String primario;
  final String secundario;
  final String fondo;
  final String texto;
  final String acento;

  MockupColors({
    required this.primario,
    required this.secundario,
    required this.fondo,
    required this.texto,
    required this.acento,
  });

  factory MockupColors.fromJson(Map<String, dynamic> json) {
    return MockupColors(
      primario: json['primario'] as String? ?? '#00CFFF',
      secundario: json['secundario'] as String? ?? '#0080FF',
      fondo: json['fondo'] as String? ?? '#080C10',
      texto: json['texto'] as String? ?? '#E0F4FF',
      acento: json['acento'] as String? ?? '#FF4D6A',
    );
  }
}

class ScreenSpec {
  final String nombre;
  final String descripcion;
  final List<String> componentes;
  final String icono;

  ScreenSpec({
    required this.nombre,
    required this.descripcion,
    required this.componentes,
    required this.icono,
  });

  factory ScreenSpec.fromJson(Map<String, dynamic> json) {
    return ScreenSpec(
      nombre: json['nombre'] as String? ?? '',
      descripcion: json['descripcion'] as String? ?? '',
      componentes: List<String>.from(json['componentes'] ?? []),
      icono: json['icono'] as String? ?? 'dashboard',
    );
  }
}
