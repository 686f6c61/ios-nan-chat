# Checklist de publicación en App Store Connect — NaN Chat v1.0.0

Guía práctica con todo lo verificado en el proyecto y los textos listos para pegar en **App Store Connect** al preparar la subida a TestFlight / App Store.

---

## 1. Estado técnico verificado en v1.0.0

- [x] **Versión y compilación**: `MARKETING_VERSION = 1.0.0`, `CURRENT_PROJECT_VERSION = 1`, lectura dinámica desde `Bundle.main` en `SettingsView`.
- [x] **Familia de dispositivos**: `TARGETED_DEVICE_FAMILY = 1` (solo iPhone para v1.0.0).
- [x] **Privacy Manifest (`ITMS-91053`)**: `PrivacyInfo.xcprivacy` creado y empaquetado en `ChatIA.app` y en `ChatIAShareExtension.appex` (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, `NSPrivacyAccessedAPICategoryUserDefaults` → `CA92.1`).
- [x] **Export Compliance**: `ITSAppUsesNonExemptEncryption = NO` declarado en `ChatIA/Info.plist`.
- [x] **Iconos iOS 18+**: `AppIcon.png` (Default), `AppIcon-Dark.png` (Dark) y `AppIcon-Tinted.png` (Tinted) en `1024×1024`.
- [x] **Seguridad y secretos**: cero claves API literales en el repositorio; Llavero `WhenUnlockedThisDeviceOnly`; red efímera HTTPS; redacción de secretos en errores.
- [x] **Aviso de IA y enlaces legales**: sección *Aviso sobre modelos de IA* + enlaces a Política de privacidad y Soporte dentro de `HelpAndPrivacyView`.
- [x] **Tests unitarios**: 58/58 tests en verde en 12 suites.

---

## 2. Capacidad recomendada antes de subir a App Store: App Group para Share Extension

`ChatIAShareExtension` ya utiliza el esquema `nanchat://share` y comprueba primero el contenedor compartido `group.dev.686f6c61.chat` (con respaldo limpio para compilaciones locales sin App Group aprovisionado).

Antes de archivar para App Store / TestFlight:
1. En **Apple Developer Portal → Identifiers**, registra el App Group `group.dev.686f6c61.chat`.
2. Activa la capacidad **App Groups** en ambos App IDs (`dev.686f6c61.chat` y `dev.686f6c61.chat.share`) y marca `group.dev.686f6c61.chat`.
3. En Xcode, añade la capacidad **App Groups** en los targets `ChatIA` y `ChatIAShareExtension` seleccionando `group.dev.686f6c61.chat` (Xcode generará los `.entitlements` firmados).
4. En una iteración posterior de producción, si ya tienes el App Group activo en todos tus perfiles, puedes retirar el respaldo de `UIPasteboard` y `sel_registerName("openURL:")` en `ShareViewController.swift` para evitar cualquier fricción con la Guideline 2.5.1.

---

## 3. App Privacy (App Store Connect)

- **Do you or your third-party partners collect data from this app?** → **No, we do not collect data from this app.**
- **Privacy Policy URL**: `https://github.com/686f6c61/ios-nan-chat/blob/main/PRIVACY.md`
- **Support URL**: `https://github.com/686f6c61/ios-nan-chat/issues`

---

## 4. Export Compliance

- Gracias a `ITSAppUsesNonExemptEncryption = NO` en `Info.plist`, App Store Connect no pedirá documentación adicional de cifrado (solo se usa HTTPS estándar de Apple / Keychain del sistema).

---

## 5. Metadatos sugeridos en español (App Store Connect)

- **Nombre**: `NaN Chat`
- **Subtítulo** (máx. 30 caracteres): `Chat IA 100 % local en iPhone`
- **Categoría principal**: Productividad (`Productivity`)
- **Categoría secundaria**: Utilidades (`Utilities`)
- **Palabras clave** (máx. 100 caracteres): `ia,chat,llm,openai,claude,anthropic,privacidad,local,byok,voz,markdown,arena`
- **Texto promocional**:
  > Conecta tus propios modelos de IA (NaN Builders, OpenAI, Claude o tus propios endpoints como OpenRouter u Ollama) con privacidad 100 % local, búsqueda web, Modo Arena, Proyectos y voz en español.
- **Capturas de pantalla**: disponibles en `docs/screenshots/` (`1206×2622`, compatible con iPhone 6.3"/6.9").

---

## 6. App Review Notes (plantilla para el revisor de Apple)

Pega este texto en **App Store Connect → App Review Information → Notes** (y si quieres facilitar la prueba en vivo al revisor, incluye una clave temporal con límite bajo de saldo que revoques tras la aprobación):

```text
NaN Chat is a 100% local Bring-Your-Own-Key (BYOK) AI chat client for iPhone.
All conversations, projects, memories, and preferences are stored locally on the device using SwiftData, and API keys are stored exclusively in the iOS Keychain (kSecAttrAccessibleWhenUnlockedThisDeviceOnly). The app does not require creating an account and does not collect any user data.

How to review the app:
1. Open Settings (gear icon in the top-left of the sidebar) and select any provider (NaN Builders, OpenAI, Claude, or add any custom OpenAI/Anthropic-compatible endpoint such as OpenRouter or Ollama).
2. Enter a valid API key for the chosen provider [OPTIONAL: or use the temporary review key provided below: <INSERT_TEMPORARY_LOW_LIMIT_KEY_HERE>].
3. Return to the main screen to start a chat, test Markdown/code rendering, toggle Web Search (DuckDuckGo requires no API key), try Arena Mode to compare two models side-by-side, manage visible models, or inspect Help & Privacy (? icon).
4. Optional permissions (Camera, Photo Library, Microphone, Speech Recognition, Face ID, Local Notifications) are requested only when the user explicitly activates the corresponding feature.

AI-generated content disclosure:
Help & Privacy clearly informs users that responses come from external user-configured AI providers and may contain inaccuracies.
```

---

## 7. Checklist final antes de pulsar *Submit for Review*

- [ ] Probar archivo **Release** (`Product → Archive`) en Xcode y confirmar cero errores de firma.
- [ ] Subir build a **TestFlight** y probar en un iPhone físico en modo Release (verificar que no hay claves precargadas, que `Ajustes → Versión` muestra `1.0.0 (1)` y que Face ID, Voz, Share Extension y Búsqueda web funcionan).
- [ ] Verificar que los enlaces `PRIVACY.md` y `issues` son accesibles públicamente en GitHub antes de enviar a revisión.
- [ ] Responder la clasificación por edades (*Age Rating*) indicando que el usuario interactúa con contenido generado dinámicamente por modelos de IA externos.
