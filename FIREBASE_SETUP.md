# Guía de Configuración de Firebase para ReqAI

Esta guía detalla paso a paso cómo conectar el proyecto ReqAI con Firebase.

---

## 1. Crear Proyecto en Firebase Console

1. Ve a [Firebase Console](https://console.firebase.google.com/)
2. Haz clic en **"Agregar proyecto"**
3. Nombre del proyecto: `reqai` (o el que prefieras)
4. Desactiva Google Analytics (no es necesario para el MVP)
5. Haz clic en **"Crear proyecto"**

---

## 2. Habilitar Authentication

1. En el panel izquierdo: **Build → Authentication**
2. Clic en **"Comenzar"**
3. En la pestaña **"Sign-in method"**, habilita **Email/Password**
4. Guarda los cambios
5. En la pestaña **"Users"**, crea manualmente los usuarios del equipo:
   - Clic en **"Agregar usuario"**
   - Ingresa email y contraseña para cada miembro

---

## 3. Crear Base de Datos Firestore

1. En el panel: **Build → Firestore Database**
2. Clic en **"Crear base de datos"**
3. Selecciona la ubicación más cercana (ej: `us-central1` o `southamerica-east1`)
4. Inicia en **modo de prueba** (luego configuramos las reglas)
5. Una vez creada, ve a **Reglas** y pega:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Solo usuarios autenticados pueden leer/escribir
    match /projects/{projectId} {
      allow read, write: if request.auth != null;
      
      match /meetings/{meetingId} {
        allow read, write: if request.auth != null;
        
        match /requirements/{reqId} {
          allow read: if request.auth != null;
          allow write: if false; // Solo Cloud Functions escriben aquí
        }
      }
    }
    
    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

---

## 4. Habilitar Storage

1. En el panel: **Build → Storage**
2. Clic en **"Comenzar"**
3. Selecciona la misma ubicación que Firestore
4. Ve a **Reglas** y pega:

```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Audios: solo usuarios autenticados pueden subir
    match /audios/{allPaths=**} {
      allow read: if false; // Cloud Functions se encarga
      allow write: if request.auth != null
                   && request.resource.size < 500 * 1024 * 1024  // Max 500MB
                   && request.resource.contentType.matches('audio/.*');
    }
    
    // Documentos: solo lectura para usuarios autenticados
    match /documents/{allPaths=**} {
      allow read: if request.auth != null;
      allow write: if false; // Solo Cloud Functions escriben aquí
    }
  }
}
```

---

## 5. Registrar la App Flutter

### Android
1. En la página principal del proyecto Firebase, clic en el ícono de **Android**
2. Nombre del paquete: `com.example.reqai` (o tu paquete personalizado)
3. Apodo: `ReqAI Android`
4. SHA-1: (opcional para el MVP, necesario para Google Sign-In)
5. Descarga **`google-services.json`**
6. Colócalo en: `android/app/google-services.json`

### iOS
1. Clic en **"Agregar app"** → ícono de **iOS**
2. Bundle ID: `com.example.reqai`
3. Apodo: `ReqAI iOS`
4. Descarga **`GoogleService-Info.plist`**
5. Colócalo en: `ios/Runner/GoogleService-Info.plist`

---

## 6. Configurar FlutterFire

Ejecuta estos comandos en la raíz del proyecto:

```bash
# Instalar FlutterFire CLI (una sola vez)
dart pub global activate flutterfire_cli

# Configurar Firebase (genera firebase_options.dart automáticamente)
flutterfire configure
```

Selecciona tu proyecto de Firebase cuando te lo pida.
Esto sobrescribirá `lib/firebase_options.dart` con los valores reales.

---

## 7. Descomentar Inicialización en main.dart

Abre `lib/main.dart` y descomenta estas líneas:

```dart
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

Y en el widget `ReqAIApp`, descomenta el bloque de `authStateProvider`
para que la app decida automáticamente si mostrar login o proyectos.

---

## 8. Deploy de Cloud Functions

```bash
# Instalar Firebase CLI (una sola vez)
npm install -g firebase-tools

# Iniciar sesión
firebase login

# Inicializar funciones en el proyecto
cd reqai
firebase init functions
# Selecciona tu proyecto
# Lenguaje: JavaScript
# NO sobrescribir index.js cuando pregunte

# Instalar dependencias
cd functions
npm install

# Configurar API keys como secretos
firebase functions:secrets:set OPENAI_API_KEY
# Ingresa tu clave de OpenAI cuando te lo pida

firebase functions:secrets:set ANTHROPIC_API_KEY
# Ingresa tu clave de Anthropic cuando te lo pida

# Deploy
firebase deploy --only functions
```

---

## 9. Variables de Entorno (API Keys)

Las API keys se manejan como **secretos de Cloud Functions** (nunca en el código):

| Secreto | Dónde obtenerlo |
|---------|-----------------|
| `OPENAI_API_KEY` | [platform.openai.com/api-keys](https://platform.openai.com/api-keys) |
| `ANTHROPIC_API_KEY` | [console.anthropic.com](https://console.anthropic.com/) |

Para verificar que están configurados:
```bash
firebase functions:secrets:access OPENAI_API_KEY
firebase functions:secrets:access ANTHROPIC_API_KEY
```

---

## 10. Verificación Final

### Checklist
- [ ] Proyecto creado en Firebase Console
- [ ] Authentication habilitado con Email/Password
- [ ] Firestore creado con reglas de seguridad
- [ ] Storage habilitado con reglas de seguridad
- [ ] `google-services.json` en `android/app/`
- [ ] `GoogleService-Info.plist` en `ios/Runner/`
- [ ] `flutterfire configure` ejecutado
- [ ] `firebase_options.dart` generado automáticamente
- [ ] Inicialización descomentada en `main.dart`
- [ ] Cloud Functions deployadas
- [ ] Secretos configurados (OPENAI_API_KEY, ANTHROPIC_API_KEY)
- [ ] Usuarios del equipo creados en Authentication
- [ ] App probada de extremo a extremo

### Probar el flujo completo
1. Ejecutar `flutter run`
2. Iniciar sesión con un usuario creado
3. Crear un proyecto de prueba
4. Grabar un audio corto de prueba
5. Verificar que se sube, se procesa y se generan los requisitos
6. Descargar el .docx generado

---

## Estructura de Firestore (referencia)

```
projects/
  {projectId}/
    nombre: string
    cliente: string
    fecha: timestamp
    createdBy: string (uid)
    status: string ("activo" | "archivado")
    
    meetings/
      {meetingId}/
        audioUrl: string
        transcription: string
        docxUrl: string
        status: string ("pendiente"|"subiendo"|"procesando"|"completado"|"error")
        errorMessage: string?
        createdAt: timestamp
        
        requirements/
          main/
            resumen: string
            problemas_identificados: array
            usuarios_del_sistema: array
            requisitos_funcionales: array
            requisitos_no_funcionales: array
            historias_de_usuario: array
            casos_de_uso: array
            restricciones: array
            supuestos: array
            proximos_pasos: array

users/
  {uid}/
    email: string
    lastLogin: string
```

---

## Costos Estimados (Firebase Plan Blaze)

Para un MVP con uso moderado:

| Servicio | Uso esperado | Costo estimado |
|----------|-------------|----------------|
| Authentication | <100 usuarios | Gratis |
| Firestore | <50K lecturas/día | Gratis (capa gratuita) |
| Storage | <5GB | Gratis (capa gratuita) |
| Cloud Functions | <2M invocaciones | Gratis (capa gratuita) |
| Whisper API | ~$0.006/minuto de audio | Variable |
| Claude API | ~$0.003-0.015/1K tokens | Variable |

**Nota:** Necesitas el plan **Blaze** (pago por uso) para usar Cloud Functions,
pero la capa gratuita cubre ampliamente el uso de un MVP.
