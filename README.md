<p align="left">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/brand/helmcode-logo-negativo.svg" />
    <source media="(prefers-color-scheme: light)" srcset="docs/brand/helmcode-logo-positivo.svg" />
    <img alt="Helmcode" src="docs/brand/helmcode-logo-positivo.svg" height="28" />
  </picture>
</p>

# NaN Chat

Desarrollado por [@686f6c61](https://github.com/686f6c61) · Marca Helmcode

![SwiftUI](https://img.shields.io/badge/SwiftUI-iOS%2018%2B-4934E1?logo=swift&logoColor=white)
![SwiftData](https://img.shields.io/badge/SwiftData-100%25%20Local-34C759)
[![iOS CI](https://github.com/686f6c61/ios-nan-chat/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/686f6c61/ios-nan-chat/actions/workflows/ios-ci.yml)
![Tests](https://img.shields.io/badge/Tests-60%20passing-34C759)
![License](https://img.shields.io/badge/License-MIT-4934E1)

**Cliente iOS nativo, rápido y 100 % local para conversar con tus modelos de IA (BYOK — *Bring Your Own Key*) sin intermediarios ni telemetría.**

Todo se queda en tu iPhone: conversaciones, proyectos, memoria local, documentos extraídos, historial de tokens y preferencias viven únicamente en SwiftData, y tus claves API se guardan cifradas en el Llavero de iOS (`WhenUnlockedThisDeviceOnly`). Tus peticiones viajan directamente desde tu dispositivo al proveedor que elijas.

---

## Capturas de pantalla

| Chat + A2UI v1.0 (Claro) | Chat + A2UI v1.0 (Oscuro Helmcode) | Proyectos y barra lateral | Modo Arena (2 modelos) |
| :---: | :---: | :---: | :---: |
| ![Chat A2UI Claro](docs/screenshots/01-chat-a2ui-light.png) | ![Chat A2UI Oscuro](docs/screenshots/02-chat-a2ui-dark.png) | ![Proyectos y barra lateral](docs/screenshots/03-sidebar-projects.png) | ![Modo Arena](docs/screenshots/04-arena.png) |

| Consumo de tokens | Ayuda y privacidad | Ajustes y proveedores | Gestor de modelos visibles |
| :---: | :---: | :---: | :---: |
| ![Consumo de tokens](docs/screenshots/05-tokens.png) | ![Ayuda y privacidad](docs/screenshots/06-help-privacy.png) | ![Ajustes](docs/screenshots/07-settings.png) | ![Gestionar modelos](docs/screenshots/08-models.png) |

---

## Funcionalidades principales

- **Streaming SSE nativo y Markdown enriquecido**: bloques de código con copia rápida, tablas, citas, encabezados y tarjetas plegables de razonamiento (`<think>`, `reasoning_content` y Anthropic thinking).
- **A2UI v1.0 interactivo**: renderiza formularios, botones, deslizadores y controles nativos en SwiftUI directamente dentro de las respuestas del asistente.
- **Búsqueda web y lectura de enlaces (`fetch_url`)**: consultas a internet desde la pastilla **Web** con DuckDuckGo (sin clave por defecto), Tavily o Brave Search, mostrando fuentes clicables.
- **Proyectos y Memoria local**: agrupa conversaciones por proyecto con prompt de sistema y documentos de referencia fijos (PDF, Markdown, código, texto plano), más memoria local persistente inyectable en tus chats.
- **Modo Arena**: lanza el mismo prompt a dos modelos en paralelo (vista apilada o A/B), compara tokens reales y continúa la conversación con el ganador.
- **Chat temporal (incógnito) y bloqueo con Face ID**: sesiones efímeras que desaparecen al cerrarlas sin tocar SwiftData, más bloqueo biométrico y difuminado automático en el selector de apps.
- **Conversación por voz continua en español**: dictado con detección de silencio y lectura frase a frase 100 % nativa en iOS (`SFSpeechRecognizer` + `AVSpeechSynthesizer`).
- **Gestor de modelos visibles**: cuando un proveedor expone decenas o cientos de modelos, busca, filtra (`Todos` / `Visibles` / `Ocultos`) y deja visibles solo tus favoritos en el chat, Ajustes y Modo Arena.
- **Presets de flujo de trabajo en 1 toque**: 6 presets integrados editables (*Asistente directo*, *Ingeniero iOS / Código*, *Redactor claro*, *Investigador con fuentes*, *Resumen ejecutivo* y *Crítico honesto*) con categorías, temperatura propia, preferencia de búsqueda web y plantilla inicial, accesibles directamente desde la barra superior del chat y las tarjetas de inicio rápido.
- **Personalidad y estilo de escritura sin fricción**: selector visual de personalidad en tarjetas (*Directo y técnico*, *Cercano*, *Editorial*, *Analítico*, *Creativo*, *Personalizada*), 11 chips de reglas rápidas en un toque (como *Sin rayas largas `—`*, *Sin relleno*, *Ir al grano*, *Español de España*, *Sin emojis* o *Código sin comentarios obvios*), barras instantáneas `+ Añadir rasgo` / `+ Añadir regla` y vista previa en vivo del prompt final.
- **Consumo de tokens sin inventar costes**: desglose real por proveedor, modelo y mes con gráficas en Swift Charts.
- **Share Extension y Atajos de iOS (App Intents)**: envía texto, enlaces, PDFs o imágenes desde cualquier app con *Enviar a NaN Chat* (`nanchat://share`) y lanza chats o modo voz desde Siri/Atajos (`nanchat://voice`, `nanchat://arena`, `nanchat://temporary`).
- **Copias de seguridad JSON sin claves**: exporta e importa todo tu espacio (chats, proyectos, memoria, presets, modelos ocultos y proveedores personalizados) en JSON **sin incluir nunca ninguna clave API**.
- **Tema claro, oscuro y negro puro OLED**, con iconos nativos de iOS 18+ (Default, Dark y Tinted).

---

## Proveedores compatibles

### Proveedores integrados

| Proveedor | Formato | URL base por defecto | Clave API |
| :--- | :--- | :--- | :--- |
| **NaN Builders** | OpenAI compatible | `https://api.nan.builders/v1` | Requerida (`sk-...`) |
| **OpenAI** | OpenAI compatible | `https://api.openai.com/v1` | Requerida (`sk-...`) |
| **Claude (Anthropic)** | Anthropic Messages | `https://api.anthropic.com/v1` | Requerida (`sk-ant-...`) |

### Proveedores propios (personalizados)

Desde **Ajustes → Proveedores y modelos libres** puedes añadir cualquier API compatible con **OpenAI** o **Anthropic**, por ejemplo:

- **OpenRouter** (`https://openrouter.ai/api/v1`)
- **Ollama** (`http://localhost:11434/v1` o red `.local`)
- **LM Studio**, **vLLM**, **LiteLLM** o cualquier endpoint HTTPS propio

---

## Arquitectura y privacidad 100 % local

NaN Chat no tiene servidores propios, cuentas de usuario, analíticas ni SDKs de rastreo:

- **Persistencia local**: SwiftData (`Conversation`, `ChatMessage`, `ProjectFolder`, `MemoryItem`, `TokenUsageRecord`) almacenado únicamente en el contenedor local del iPhone.
- **Claves en Llavero blindado**: `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` (sin sincronización en iCloud, sin copias sin cifrar e inaccesibles con el teléfono bloqueado).
- **Red efímera y endurecida**: `URLSessionConfiguration.ephemeral` (sin `Cache.db`, sin cookies persistentes ni almacenamiento de credenciales en disco), bloqueo de `http://` fuera de `localhost`/`.local` y limpieza automática de cabeceras sensibles (`Authorization`, `x-api-key`) en redirecciones entre dominios.
- **Privacy Manifest (`PrivacyInfo.xcprivacy`)** incluido tanto en `ChatIA` como en `ChatIAShareExtension` declarando `NSPrivacyTracking = false` y cero datos recopilados.

Consulta todos los detalles en [PRIVACY.md](PRIVACY.md) y [SECURITY.md](SECURITY.md).

---

## Compilación e instalación con Xcode

### Requisitos

- macOS con **Xcode 16+** (Swift 6 / SDK iOS 18+)
- iPhone con **iOS 18.0 o superior** (objetivo v1.0.0: solo iPhone)

### Compilar y ejecutar tests en Simulador

```bash
xcodebuild test \
  -project ChatIA.xcodeproj \
  -scheme ChatIA \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  -skipPackagePluginValidation \
  -skipMacroValidation \
  -derivedDataPath .build
```

### Semilla opcional de claves en desarrollo (`#if DEBUG`)

El código fuente **no contiene ninguna clave API**. Si quieres precargar claves únicamente durante depuración local en Xcode, añade las variables de entorno opcionales en **Edit Scheme → Run → Arguments → Environment Variables**:

- `NAN_BUILDERS_API_KEY`

Estas variables solo se leen en compilaciones `DEBUG` y nunca entran en un binario `Release`.

### Compilar con un LLM (copia y pega)

¿No quieres pelearte con certificados y Bundle IDs? Abre un agente de código (Claude Code, Cursor, Codex, Grok Bot…) en la raíz del repositorio y pégale esto:

```text
Lee docs/BUILD_WITH_AI.md y síguelo de principio a fin para compilar e instalar NaN Chat en mi iPhone:
verifica Xcode y que el iPhone está conectado con Modo de desarrollador, detecta mi Apple Team ID
con "security find-identity -v -p codesigning", cambia DEVELOPMENT_TEAM y los Bundle IDs
dev.686f6c61.chat* por unos míos únicos (sin App Group si uso cuenta gratuita), compila con xcodebuild
(-allowProvisioningUpdates -skipPackagePluginValidation -skipMacroValidation), instala y lanza la app
con xcrun devicectl. No hagas commit de mi Team ID ni de mis Bundle IDs. Pregúntame solo lo que
únicamente yo pueda hacer (iniciar sesión con mi Apple ID, desbloquear el iPhone, confiar en el certificado).
```

### Instalar en tu iPhone (manual en Xcode)

1. Añade tu Apple ID en **Xcode → Settings → Accounts** (vale una cuenta gratuita: firma de 7 días, sin App Groups).
2. En *Signing & Capabilities* de `ChatIA`, `ChatIAShareExtension` y `ChatIATests`, elige tu **Team** y cambia los Bundle IDs `dev.686f6c61.chat*` por unos propios.
3. Activa el **Modo de desarrollador** en el iPhone, conéctalo, selecciónalo y pulsa **Run** (`⌘R`).
4. La primera vez: *Ajustes → General → VPN y gestión de dispositivos → [tu cuenta] → Confiar*.

Guía completa (comandos de terminal, detección del Team ID, App Groups y errores comunes): [docs/BUILD_WITH_AI.md](docs/BUILD_WITH_AI.md).

---

## Integración continua y releases

- **`ios-ci.yml`**: en cada push o pull request a `main` con cambios de código (los cambios solo de documentación se ignoran) compila la app y ejecuta los tests en un simulador iOS. También se puede lanzar a mano desde la pestaña *Actions*.
- **`release.yml`**: al subir un tag `v*` (por ejemplo `git tag v1.1.0 && git push origin v1.1.0`) vuelve a pasar los tests y publica automáticamente la Release de GitHub con las notas de la versión correspondiente de `CHANGELOG.md`.

## Documentación y cumplimiento Apple

- [CHANGELOG.md](CHANGELOG.md) — Historial de versiones (*Keep a Changelog*)
- [PRIVACY.md](PRIVACY.md) — Política de privacidad y etiqueta de privacidad de App Store
- [SECURITY.md](SECURITY.md) — Modelo de seguridad, blindaje de API keys y reporte de vulnerabilidades
- [docs/APP_STORE_CHECKLIST.md](docs/APP_STORE_CHECKLIST.md) — Guía lista para App Store Connect, App Review Notes y checklist de envío
- [LICENSE](LICENSE) — Licencia MIT
