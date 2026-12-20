# Changelog

Todos los cambios notables de **NaN Chat** se documentan en este archivo siguiendo el formato [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Versionado Semántico](https://semver.org/lang/es/).

## [1.1.0] - 2026-12-20

### Añadido
- **Integración continua y releases automáticas (GitHub Actions)**: `ios-ci.yml` compila y ejecuta los tests en un simulador iOS en cada cambio de código en `main` y en cada pull request (con caché de SwiftPM y cancelación de ejecuciones previas), y `release.yml` vuelve a pasar los tests y publica la Release de GitHub con las notas de esta sección al subir un tag `v*`.
- **Presets reales de flujo de trabajo (`PromptPreset`, `PresetSwitcherPill`, `ChatView`, `PromptPresetsView`)**:
  - Modelo enriquecido y retrocompatible con **categorías** (*General*, *Código*, *Escritura*, *Análisis*, *Productividad*), **plantilla inicial opcional** (`starterPrompt`), **temperatura propia** y **preferencia de búsqueda web** (`webSearchPreferred`).
  - **6 presets integrados en español** listos para usar, editables y restaurables sin borrar los propios: *Asistente directo*, *Ingeniero iOS / Código*, *Redactor claro*, *Investigador con fuentes*, *Resumen ejecutivo* y *Crítico honesto*.
  - **Selector rápido en el chat (`PresetSwitcherPill`)** junto al selector de modelo/proveedor y **tarjetas de arranque rápido en chats vacíos** para activar un preset en un toque (aplicando instrucciones, temperatura, búsqueda web y plantilla inicial), más atajos directos a *Gestionar presets* y *Personalidad y escritura*.
  - **Editor completo de presets**: filtro por categorías, selector de iconos SF Symbols, deslizador de temperatura con accesos rápidos (`0.2` / `0.5` / `0.8`), preferencia de búsqueda web, duplicación, reordenación y vista previa desplegable.
  - Persistencia del preset activo por conversación (`activePresetID` en SwiftData, ramificación y copias JSON).
- **Personalidad y estilo de escritura simplificados (`WritingStyleConfig`, `WritingStyleSettingsView`)**:
  - **Selector visual de personalidad en tarjetas** (incluyendo el nuevo perfil *Editorial*) con descripción en una línea.
  - **11 chips de reglas rápidas de un toque**: *Sin rayas largas (`—`)*, *Sin frases de relleno*, *Ir al grano primero*, *Respuestas breves*, *Tuteo cercano*, *Español de España*, *Usar listas claras*, *Prosa sin listas*, *Sin emojis*, *Cuestionar supuestos* y *Código sin comentarios obvios*.
  - **Barras instantáneas `+ Añadir rasgo` y `+ Añadir regla`** directamente en pantalla (sin modales ni cajas de texto multilínea incómodas), sugerencias de un toque, eliminación directa con `×` o gesto de deslizar, migración automática de reglas heredadas y **vista previa desplegable** de las instrucciones finales enviadas al modelo.
- **Crédito de autoría (`@686f6c61`)**: atribución visible con enlace a [github.com/686f6c61](https://github.com/686f6c61) en `ProviderProfile` (`AppBranding`), **Ayuda y privacidad**, **Ajustes** y `README.md`.
- **Guía de compilación y firma lista para LLM (`docs/BUILD_WITH_AI.md`)**: runbook en español para que cualquier agente de código verifique Xcode y el iPhone, detecte el Team ID (`security find-identity` + OU del certificado), sustituya Team ID, Bundle IDs y App Group, compile con `xcodebuild` e instale y lance con `xcrun devicectl`; incluye cuenta gratuita vs. Apple Developer Program, confianza del certificado y errores comunes. Nueva sección **«Compilar con un LLM (copia y pega)»** y resumen manual de 4 pasos en `README.md`.

### Cambiado
- **Higiene del repositorio (`.gitignore`)**: endurecido para ignorar estrictamente artefactos de compilación (`.build-*/`, `DerivedData/`, `*.xcresult`), estado local de Xcode (`xcuserdata/`, `*.xcuserdatad`), claves/certificados (`.env*`, `*.pem`, `*.p12`, `*.mobileprovision`) y archivos temporales o de trabajo local.
- **Identidad visual oficial de Helmcode**:
  - **Iconos y pantalla de arranque**: rediseño completo a sangre completa (`1024×1024`, Light `#4934E1`, Dark `#0A0A0A` + `#818CF8`, Tinted monocromo) y `LaunchEmblem` generados a partir del isotipo hexagonal isométrico oficial de Helmcode sin gradientes ni brillos.
  - **Paleta y superficies (`BrandTheme` / `AppTheme` / `AccentColor`)**: acento índigo oficial `#4934E1` (`#818CF8` para texto e iconos en modo oscuro con contraste accesible), superficies oscuras `#0A0A0A` / `#111111` / `#161616`, hairlines `rgba(255,255,255,0.09)` manteniendo el modo Claro y el modo **OLED negro puro (`#000000`)**, pesos tipográficos sobrios y gráfica de tokens de **NaN Builders** en `#4934E1` plano.
  - **Branding en la app y documentación**: lockup oficial de Helmcode (*NaN Chat · by Helmcode*) en **Ayuda y privacidad**, splash y Ajustes, más cabecera adaptativa claro/oscuro en `README.md` y activos vectoriales en `docs/brand/`.

## [1.0.0] - 2026-12-20

### Añadido
- **Marca NaN Chat**: identidad completa en la app, Share Extension (*Enviar a NaN Chat*), Atajos de iOS, notificaciones, Face ID, copias de seguridad (`nan-chat-backup-*.json`) y esquema URL `nanchat://` (manteniendo compatibilidad con `chat686f6c61://`).
- **Proveedores integrados y propios**: soporte nativo para **NaN Builders**, **OpenAI** y **Claude (Anthropic)**, más alta libre de proveedores personalizados compatibles con OpenAI o Anthropic (como **OpenRouter**, **Ollama**, **LM Studio** o servidores locales).
- **Gestor de modelos visibles**: pantalla *Gestionar modelos* por proveedor con buscador, filtros (`Todos`, `Visibles`, `Ocultos`) y acciones rápidas (*Mostrar todos*, *Solo el actual*) aplicadas al chat, Ajustes, Chat temporal y Modo Arena.
- **Espacio de Ayuda y privacidad**: diagnóstico de seguridad en tiempo real (Face ID, difuminado en selector de apps, claves en Llavero local, endpoints HTTPS/local), guía rápida, aviso sobre respuestas de IA externa y enlaces directos a Política de privacidad y Soporte.
- **Streaming SSE + Markdown + A2UI v1.0**: renderizado nativo de bloques de código, tablas, tarjetas de razonamiento y componentes interactivos A2UI v1.0 en SwiftUI.
- **Búsqueda web y `fetch_url`**: integración nativa con DuckDuckGo (sin clave), Tavily y Brave Search con fuentes clicables y síntesis garantizada para modelos locales o sin herramientas en el segundo turno.
- **Proyectos, Memoria local, Modo Arena, Chat temporal y Voz**: carpetas con prompt y documentos de referencia, recuerdos locales, comparación de 2 modelos en paralelo, sesiones incógnito y conversación por voz continua en español.
- **Consumo de tokens y copias JSON**: estadísticas reales por proveedor, modelo y mes en Swift Charts, y exportación/importación JSON sin claves API.
- **Iconos iOS 18+**: variantes Default, Dark y Tinted en `AppIcon.appiconset`.

### Seguridad
- Almacenamiento de API keys en Llavero de iOS con `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` y migración automática de entradas previas.
- `SecureNetworkSession` efímera (`URLSessionConfiguration.ephemeral`) sin caché en disco (`Cache.db`) ni cookies persistentes.
- Validación estricta de endpoints (`https://` obligatorio salvo `localhost`, `127.0.0.1`, `::1` y `.local`).
- Eliminación automática de cabeceras `Authorization` y `x-api-key` en redirecciones entre dominios distintos.
- Redacción automática de patrones de claves API en mensajes de error y visualización únicamente mediante huella (`Guardada en Llavero (••••XXXX)`).
- Eliminación de claves literales en `#if DEBUG` (sustituidas por variables de entorno opcionales en Xcode Scheme).
- Difuminado automático de la app al pasar al selector de aplicaciones.

### Cumplimiento Apple
- Añadido `PrivacyInfo.xcprivacy` en los targets `ChatIA` y `ChatIAShareExtension` (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, `NSPrivacyAccessedAPICategoryUserDefaults` con motivo `CA92.1`).
- Añadido `ITSAppUsesNonExemptEncryption = NO` en `ChatIA/Info.plist`.
- Lectura dinámica de versión (`CFBundleShortVersionString` y `CFBundleVersion`) en `SettingsView`.
- Enfoque inicial solo iPhone (`TARGETED_DEVICE_FAMILY = 1`) con versión `1.0.0 (1)`.
- Actualización de `AVAudioSession` a `.allowBluetoothHFP` para el SDK de iOS moderno.
- Actualización de `ChatIAShareExtension` al esquema `nanchat://share` con soporte de contenedor compartido App Group (`group.dev.686f6c61.chat`) y respaldo limpio.
- Suite verificada con **56/56 tests en verde** en 12 suites.
