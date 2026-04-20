# ReqAI

ReqAI es una app Flutter para convertir reuniones con clientes en requisitos de software estructurados. Permite crear proyectos, registrar reuniones por audio o texto manual, extraer requisitos con IA y generar tareas y documentos a partir de esos resultados.

## Como funciona

1. El usuario inicia sesion con Supabase Auth.
2. La app muestra la lista de proyectos guardados en Supabase.
3. Dentro de cada proyecto se puede:
	- grabar una reunion en audio,
	- pegar una transcripcion manual,
	- o generar una maquetacion conceptual con IA.
4. Si se sube audio, la app lo envia, lo transcribe con Whisper via Groq y despues extrae requisitos usando OpenRouter.
5. Los requisitos se guardan en la base de datos y se generan tareas automaticamente a partir de los requisitos funcionales.
6. La pantalla de resultados muestra:
	- transcripcion,
	- requisitos,
	- diagrama Mermaid,
	- exportacion o comparticion del documento final.

## Flujo principal

- Login con Supabase.
- Lista de proyectos.
- Detalle del proyecto.
- Nueva reunion por grabacion o texto manual.
- Extraccion de requisitos con IA.
- Visualizacion de resultados y tareas.

## Stack tecnico

- Flutter para la app cliente.
- Supabase para autenticacion, base de datos y realtime.
- Dio para llamadas HTTP a servicios externos.
- Groq Whisper para transcripcion de audio.
- OpenRouter para extraccion de requisitos y generacion de mockups.
- Riverpod para gestion de dependencias y estado.

## Variables de entorno

Este proyecto ya no deja claves hardcodeadas en el cliente. La configuracion sensible se carga desde un archivo local `.env` que no se sube a git.

Archivo compartible:

- `.env.example`: plantilla publica sin secretos.

Archivo privado:

- `.env`: contiene las claves reales y esta ignorado por `.gitignore`.

Variables esperadas:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `OPENROUTER_API_KEY`
- `OPENROUTER_BASE_URL`
- `OPENROUTER_HTTP_REFERER`
- `OPENROUTER_X_TITLE`
- `GROQ_API_KEY`
- `OPENAI_API_KEY`
- `ANTHROPIC_API_KEY`

## Configuracion local

1. Crea un archivo `.env` usando `.env.example` como base.
2. Completa las claves reales necesarias.
3. Instala dependencias:

```bash
flutter pub get
```

4. Ejecuta la app:

```bash
flutter run
```

## Seguridad al compartir el repositorio

- No subas `.env`.
- No pongas `service_role` de Supabase en Flutter.
- La `anon key` de Supabase puede estar en el cliente, pero la seguridad real debe estar en las politicas RLS de la base de datos.
- Si otra persona va a trabajar sobre datos reales, revisa usuarios, permisos y politicas antes de compartir acceso.

## Estructura relevante

- `lib/main.dart`: arranque de la app y carga de variables de entorno.
- `lib/services/auth_service.dart`: autenticacion con Supabase.
- `lib/services/firestore_service.dart`: acceso a proyectos, reuniones, requisitos y tareas en Supabase.
- `lib/services/ai_service.dart`: integracion con OpenRouter y Groq.
- `lib/screens/project_detail_screen.dart`: flujo de transcripcion manual y acceso a reuniones.
- `lib/screens/recording_screen.dart`: grabacion, subida y procesamiento de audio.
- `lib/screens/results_screen.dart`: visualizacion de transcripcion, requisitos, diagrama y documento.

## Estado del backend

Actualmente la app usa Supabase en el cliente. La carpeta `functions/` contiene logica separada para Firebase Functions, pero el flujo principal de la app se apoya en los servicios configurados desde Flutter.
