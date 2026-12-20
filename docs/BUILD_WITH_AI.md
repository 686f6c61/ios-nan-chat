# Compilar NaN Chat con un LLM (guía de firma y compilación)

Esta guía está pensada para pasársela **tal cual a cualquier LLM o agente de código** (Claude Code, Cursor, Codex, Grok Bot…) y que haga todo el proceso: detectar tu Apple Team ID y tu iPhone, cambiar los identificadores, compilar, instalar y abrir **NaN Chat** en tu dispositivo. También sirve como manual paso a paso para hacerlo a mano.

## Prompt rápido para pegar en tu LLM

```text
Estás en la raíz del repositorio de NaN Chat (app iOS en SwiftUI, proyecto ChatIA.xcodeproj).
Lee y sigue docs/BUILD_WITH_AI.md de principio a fin para compilar e instalar la app en mi iPhone.
1. Verifica Xcode, Command Line Tools y que mi iPhone está conectado y con Modo de desarrollador.
2. Detecta mi Team ID de Apple con "security find-identity -v -p codesigning". Si no hay certificado
   "Apple Development", dime exactamente cómo añadir mi Apple ID en Xcode → Settings → Accounts y espera.
3. Sustituye DEVELOPMENT_TEAM (B7WT2DTQ4N) y los Bundle IDs dev.686f6c61.chat* por los míos
   (prefijo único, p. ej. com.<miusuario>.nanchat). Si uso cuenta gratuita, no configures App Groups.
4. Compila con xcodebuild (-allowProvisioningUpdates -skipPackagePluginValidation -skipMacroValidation),
   instala con "xcrun devicectl device install app" y lanza la app con "xcrun devicectl device process launch".
5. Si falla, consulta la sección "Solución rápida de errores comunes" y reinténtalo.
6. No hagas commit de mi Team ID ni de mis Bundle IDs. Al terminar, resume lo que cambiaste.
Pregúntame solo cuando necesites algo que únicamente yo puedo hacer (iniciar sesión con mi Apple ID,
desbloquear el iPhone o confiar en el certificado).
```

## Valores del proyecto que hay que conocer

Todos están en `ChatIA.xcodeproj/project.pbxproj` (configuraciones Debug y Release):

| Ajuste | Valor actual | Dónde |
|---|---|---|
| `DEVELOPMENT_TEAM` | `B7WT2DTQ4N` (2 apariciones) | Equipo de firma del autor |
| `PRODUCT_BUNDLE_IDENTIFIER` app | `dev.686f6c61.chat` | Target `ChatIA` |
| `PRODUCT_BUNDLE_IDENTIFIER` extensión | `dev.686f6c61.chat.share` | Target `ChatIAShareExtension` |
| `PRODUCT_BUNDLE_IDENTIFIER` tests | `dev.686f6c61.chat.tests` | Target `ChatIATests` |
| App Group | `group.dev.686f6c61.chat` | `ChatIA/Services/AppActionRouter.swift` y `ChatIAShareExtension/ShareViewController.swift` |
| Firma | `CODE_SIGN_STYLE = Automatic` | Todos los targets |

- Esquemas: `ChatIA` (app + extensión) y `ChatIAShareExtension`.
- El repositorio **no incluye archivos `.entitlements`**: el App Group no está activado como capability por defecto y la app funciona sin él.

## Paso 1 — Verificar entorno y requisitos previos

```bash
sw_vers                      # macOS
xcodebuild -version          # Xcode reciente (el proyecto usa Swift 6 y dependencias que piden Swift 6.x actual)
xcode-select -p              # debe apuntar a /Applications/Xcode.app/Contents/Developer
xcrun devicectl list devices # el iPhone debe aparecer como "connected"
```

- Si `xcode-select -p` apunta a CommandLineTools: `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.
- Primera vez con Xcode: `sudo xcodebuild -license accept` y `xcodebuild -runFirstLaunch`.
- El iPhone necesita **iOS 18.0 o superior**, conectado por cable (o en la misma red tras emparejarlo), desbloqueado y con "Confiar en este ordenador" aceptado.
- **Modo de desarrollador**: en el iPhone, *Ajustes → Privacidad y seguridad → Modo de desarrollador* → activar → reiniciar → confirmar "Activar". Si la opción no aparece, conecta el iPhone y abre Xcode (*Window → Devices and Simulators*) una vez; entonces aparece.

## Paso 2 — Configurar certificado / Apple ID y detectar `DEVELOPMENT_TEAM`

### Cuenta gratuita vs. Apple Developer Program

| | Cuenta gratuita (Personal Team) | Apple Developer Program (99 $/año) |
|---|---|---|
| Coste | Gratis, solo un Apple ID | 99 $ al año |
| Validez de la firma | **7 días** (se renueva volviendo a compilar desde Xcode) | 1 año |
| Apps instaladas a la vez | Máximo **3** apps activas | Sin ese límite |
| App Groups | **No** disponibles | Sí, completos |
| TestFlight / App Store | No | Sí |

Con la cuenta gratuita NaN Chat funciona perfectamente: la extensión de compartir usa un respaldo automático cuando no hay App Group.

### Añadir el Apple ID y generar el certificado (lo hace la persona, no el LLM)

1. Abre Xcode → **Settings…** (`⌘,`) → pestaña **Accounts**.
2. Pulsa **`+`** → **Apple ID** → inicia sesión.
3. Selecciona tu equipo (p. ej. "Tu Nombre (Personal Team)") → **Manage Certificates…** → **`+`** → **Apple Development**.
4. Cierra la ventana. El certificado queda en el llavero de inicio de sesión.

### Detectar el Team ID automáticamente (comandos para el LLM)

```bash
# 1) Listar identidades de firma válidas
security find-identity -v -p codesigning
#   1) ABCDEF... "Apple Development: tu@correo.com (XXXXXXXXXX)"
#   Ojo: el valor entre paréntesis del nombre NO siempre es el Team ID.

# 2) Leer el OU (Organizational Unit) del certificado = Team ID real
security find-certificate -a -c "Apple Development" -p ~/Library/Keychains/login.keychain-db \
  | awk '/BEGIN CERT/{n++} {print > "/tmp/nan_cert_" n ".pem"}'
for f in /tmp/nan_cert_*.pem; do
  openssl x509 -in "$f" -noout -subject -enddate
done
rm -f /tmp/nan_cert_*.pem
#   subject=... OU=TEAMID12345, O=Tu Nombre ...   ← ese OU es tu DEVELOPMENT_TEAM
```

- Si hay varios certificados, elige el que no haya caducado (`notAfter`) y pregunta al usuario cuál usar.
- Si no aparece ninguno: el usuario debe completar el apartado anterior en Xcode. El LLM no puede iniciar sesión con el Apple ID por él.
- Alternativa: en Xcode → *Settings → Accounts*, el Team ID aparece al seleccionar el equipo; o en developer.apple.com → *Membership details* (cuenta de pago).

## Paso 3 — Cambiar Bundle IDs, Team ID y App Group a los del usuario

Los Bundle IDs deben ser **únicos a nivel global**: `dev.686f6c61.chat` ya está registrado por el equipo del autor y no se puede reutilizar. Usa un prefijo propio, por ejemplo `com.<usuario>.nanchat` (solo letras, números, puntos y guiones).

```bash
TEAM_ID="TEAMID12345"            # el OU detectado en el paso 2
BUNDLE_PREFIX="com.miusuario.nanchat"
PBX="ChatIA.xcodeproj/project.pbxproj"

cp "$PBX" "$PBX.bak"
sed -i '' \
  -e "s/DEVELOPMENT_TEAM = B7WT2DTQ4N;/DEVELOPMENT_TEAM = $TEAM_ID;/g" \
  -e "s/PRODUCT_BUNDLE_IDENTIFIER = dev\.686f6c61\.chat\.share;/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_PREFIX.share;/g" \
  -e "s/PRODUCT_BUNDLE_IDENTIFIER = dev\.686f6c61\.chat\.tests;/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_PREFIX.tests;/g" \
  -e "s/PRODUCT_BUNDLE_IDENTIFIER = dev\.686f6c61\.chat;/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_PREFIX;/g" \
  "$PBX"

# Comprobación: deben salir tus valores (2 equipos, 6 bundle IDs) y ninguno de los originales
grep -n "DEVELOPMENT_TEAM\|PRODUCT_BUNDLE_IDENTIFIER" "$PBX"
grep -c "686f6c61\|B7WT2DTQ4N" "$PBX"   # esperado: 0
```

Reglas: la extensión **debe** empezar por el Bundle ID de la app (`<app>.share`); si el pbxproj trae `DEVELOPMENT_TEAM` solo en algunos targets, Xcode hereda el del proyecto, no añadas más.

### Si usas cuenta gratuita (Personal Team)

- **No toques el App Group.** El proyecto no tiene la capability *App Groups* activada, así que compila tal cual. La app y la extensión comprueban `group.dev.686f6c61.chat` y, si no existe, usan el respaldo automático (esquema `nanchat://share`), sin perder funcionalidad principal.
- Compila el esquema `ChatIA` directamente.
- Si Xcode se queja de *App Groups* (por ejemplo porque alguien la añadió), elimínala en *Signing & Capabilities* de `ChatIA` y `ChatIAShareExtension` (botón papelera de la capability).
- Ten en cuenta el límite de 3 apps: la extensión de compartir cuenta junto a la app.

### Si tienes Apple Developer Program (opcional, para compartir con App Group)

1. Elige un App Group propio, p. ej. `group.com.miusuario.nanchat`.
2. Sustituye la cadena en el código:
   ```bash
   sed -i '' "s/group\.dev\.686f6c61\.chat/group.com.miusuario.nanchat/g" \
     ChatIA/Services/AppActionRouter.swift ChatIAShareExtension/ShareViewController.swift
   ```
3. En Xcode → target `ChatIA` y `ChatIAShareExtension` → *Signing & Capabilities* → **+ Capability → App Groups** → marca tu grupo. Con firma automática y `-allowProvisioningUpdates` Xcode registra el grupo y crea los `.entitlements`.

### Regla importante para el LLM: no commitear datos personales

Si el usuario piensa enviar un PR al repositorio original, **no hagas commit** de `project.pbxproj`, del cambio de App Group ni de los `.entitlements` generados. Opciones:

```bash
git update-index --assume-unchanged ChatIA.xcodeproj/project.pbxproj   # ocultar cambios locales
# o deshacer al terminar:
git checkout -- ChatIA.xcodeproj/project.pbxproj ChatIA/Services/AppActionRouter.swift ChatIAShareExtension/ShareViewController.swift
```

## Paso 4 — Compilar e instalar

### Opción A — Desde Xcode (interfaz)

1. Abre `ChatIA.xcodeproj`. Espera a que termine *Resolving Package Graph* (SwiftPM).
2. En cada target (`ChatIA`, `ChatIAShareExtension`, `ChatIATests`) → *Signing & Capabilities*: marca *Automatically manage signing*, elige tu **Team** y revisa el **Bundle Identifier**.
3. Si Xcode pide confiar en macros o plugins de paquetes ("Trust & Enable"), acéptalo.
4. Selecciona el esquema `ChatIA` y tu iPhone como destino → **Run** (`⌘R`).

### Opción B — Por terminal (ideal para el LLM)

```bash
# 1) Identificador del iPhone conectado (columna "Identifier" de devicectl)
xcrun devicectl list devices
DEVICE_ID="<Identifier del iPhone>"

# 2) Compilar para el dispositivo (los tres flags finales son obligatorios)
xcodebuild build \
  -project ChatIA.xcodeproj \
  -scheme ChatIA \
  -configuration Debug \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath .build-device \
  -allowProvisioningUpdates \
  -skipPackagePluginValidation \
  -skipMacroValidation

# Si -destination "id=..." no encuentra el dispositivo, usa el UDID de:
#   xcrun xctrace list devices
# o compila genérico con -destination 'generic/platform=iOS'

# 3) Instalar
APP_PATH=".build-device/Build/Products/Debug-iphoneos/ChatIA.app"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP_PATH"

# 4) Lanzar (Bundle ID de la app tras el paso 3)
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_PREFIX"
```

- `-allowProvisioningUpdates` permite a xcodebuild registrar el dispositivo y crear perfiles con tu cuenta de Xcode.
- `-skipPackagePluginValidation -skipMacroValidation` evitan el bloqueo de macros/plugins de SwiftPM en la línea de comandos.
- `.build-device` ya está en `.gitignore`.
- Para comprobar el Bundle ID real del binario: `/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP_PATH/Info.plist"`.

## Paso 5 — Confiar en el certificado en el iPhone (primer arranque)

La primera vez, iOS bloquea apps firmadas por un desarrollador nuevo ("Desarrollador no fiable") y `devicectl process launch` falla.

En el iPhone: *Ajustes → General → VPN y gestión de dispositivos → [Tu cuenta de desarrollador / Apple Development: tu@correo] → Confiar "…" → Confiar*. Después vuelve a lanzar la app (desde el icono o con el comando del paso 4).

## Solución rápida de errores comunes

| Error | Causa | Solución |
|---|---|---|
| *Failed to register bundle identifier* / *The app identifier "dev.686f6c61.chat" cannot be registered to your development team* | El Bundle ID ya pertenece a otro equipo | Repite el paso 3 con un prefijo único (`com.<usuario>.nanchat`) |
| *No Account for Team "B7WT2DTQ4N"* / *No signing certificate "iOS Development" found* | Team ID del autor o sin certificado | Paso 2 (añadir Apple ID) y paso 3 (cambiar `DEVELOPMENT_TEAM`) |
| *Macro "…" must be enabled before it can be used* / *Validate plug-in* | Validación de macros/plugins de SwiftPM | Añade `-skipPackagePluginValidation -skipMacroValidation` o pulsa *Trust & Enable* en Xcode |
| *Personal development teams … do not support the App Groups capability* | Cuenta gratuita con App Groups | Quita la capability App Groups en ambos targets (paso 3, cuenta gratuita) |
| *Developer Mode disabled* / dispositivo no disponible | Modo de desarrollador apagado | Paso 1: activar Modo de desarrollador y reiniciar |
| *Device is locked* / *The device is passcode protected* | iPhone bloqueado | Desbloquéalo y reintenta la instalación/lanzamiento |
| *Unable to launch … invalid code signature / not trusted* | Certificado no confiado | Paso 5 |
| La app deja de abrir tras una semana | Firma de cuenta gratuita caducada (7 días) | Vuelve a compilar e instalar (paso 4); los datos de la app se conservan |
| *Maximum number of apps for free development profiles* | Límite de 3 apps de cuenta gratuita | Borra del iPhone otra app firmada con tu Personal Team |
| Errores de versión de Swift al resolver paquetes | Xcode antiguo | Actualiza Xcode a la última versión estable |
