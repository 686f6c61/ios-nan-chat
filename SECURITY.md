# Seguridad — NaN Chat

La seguridad de tus claves API y conversaciones locales es un pilar de diseño en **NaN Chat**. Este documento describe las medidas técnicas implementadas y cómo reportar vulnerabilidades.

---

## Modelo de seguridad implementado

### 1. Blindaje del Llavero (Keychain)
- Todas las claves API (proveedores integrados, proveedores propios y buscadores Tavily/Brave) se guardan en el Llavero de iOS con `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- Las claves **no se sincronizan con iCloud**, **no se restauran en copias sin cifrar en otros dispositivos** y **no son accesibles mientras el iPhone está bloqueado**.
- Las claves heredadas de versiones de desarrollo anteriores se migran automáticamente a este nivel de accesibilidad.
- En la interfaz de Ajustes las claves nunca se muestran en texto claro una vez guardadas: solo se muestra una huella mínima (`Guardada en Llavero (••••XXXX)`).

### 2. Sesión de red efímera (`SecureNetworkSession`)
- Las peticiones a proveedores de IA se realizan mediante `URLSessionConfiguration.ephemeral`:
  - Sin caché HTTP en disco (`Cache.db`).
  - Sin almacenamiento de cookies persistentes.
  - Sin almacenamiento de credenciales en caché de disco.

### 3. Validación estricta de endpoints y redirecciones
- `SecurityGuard.validateEndpointURL(_:)` exige **HTTPS** para cualquier proveedor remoto.
- Solo se permite `http://` para direcciones locales de desarrollo o red doméstica (`localhost`, `127.0.0.1`, `::1` y dominios `.local`).
- El delegado de redirecciones (`SecureRedirectDelegate`) elimina automáticamente cabeceras sensibles (`Authorization`, `x-api-key`, `api-key`) si un servidor intenta redirigir una petición a un dominio distinto.

### 4. Higiene de errores, backups y código fuente
- `SecurityGuard.redactSecrets(in:)` redacta automáticamente patrones habituales de claves (`sk-`, `sk-ant-`, `sk-or-`, `lrsk-`, `tvly-`, tokens `Bearer`) antes de mostrar cualquier error al usuario.
- Las copias de seguridad JSON (`BackupService`) **excluyen explícitamente todas las claves API**.
- El código fuente no contiene ninguna clave API embebida. En compilaciones `DEBUG` solo se leen variables de entorno opcionales definidas localmente por el desarrollador en el Scheme de Xcode.

### 5. Protección física en el dispositivo
- Bloqueo opcional de la aplicación mediante **Face ID**.
- Difuminado automático de la pantalla cuando la app entra en el selector de aplicaciones de iOS (*App Switcher*) para evitar capturas accidentales de chats o ajustes.
- **Chat temporal**: modo incógnito en memoria que no persiste mensajes en SwiftData.

---

## Reporte de vulnerabilidades

Si descubres un problema de seguridad en NaN Chat:

1. **No publiques** detalles explotables ni claves reales en una *issue* pública.
2. Usa **GitHub Security Advisories** (*Report a vulnerability*) en el repositorio o contacta directamente con el mantenedor (`686f6c61`) indicando:
   - Versión de NaN Chat e iOS.
   - Pasos claros para reproducir el problema.
   - Impacto estimado y, si es posible, mitigación sugerida.

Responderemos lo antes posible para confirmar el reporte y publicar una corrección.
