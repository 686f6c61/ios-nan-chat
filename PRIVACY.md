# Política de privacidad — NaN Chat

**Última actualización:** 20 de diciembre de 2026  
**Responsable:** Rafael Benítez (`686f6c61`)

## Resumen ejecutivo

**NaN Chat no recopila, almacena, vende ni comparte ningún dato personal en servidores propios.** Toda la información que creas o guardas en la aplicación permanece exclusivamente en tu iPhone.

---

## Etiqueta de privacidad de App Store (*Privacy Nutrition Label*)

- **Datos no recopilados (*Data Not Collected*)**: NaN Chat no recopila ningún tipo de dato personal ni de uso.
- **Rastreo (*Tracking*)**: **No**. `NSPrivacyTracking` está configurado como `false` y la app no integra SDKs de publicidad ni analíticas de terceros.

---

## Dónde se guardan tus datos

1. **Conversaciones, proyectos, memoria local, presets, documentos extraídos e historial de tokens**: se almacenan únicamente en la base de datos local **SwiftData** dentro del contenedor privado de la app en tu iPhone.
2. **Claves API**: se guardan exclusivamente en el **Llavero cifrado de iOS** (*Keychain*) con el nivel `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. Nunca salen de tu dispositivo hacia servidores de NaN Chat, no se sincronizan con iCloud ni se incluyen en copias de seguridad JSON exportadas.
3. **Preferencias de interfaz**: se guardan localmente en `UserDefaults` (declarado en `PrivacyInfo.xcprivacy` bajo el motivo oficial `CA92.1`).

---

## Conexiones directas a terceros que tú eliges

NaN Chat es un cliente **BYOK (*Bring Your Own Key*)**:

- **Proveedores de IA**: cuando envías un mensaje, imagen o texto extraído de un documento, la petición viaja **directamente desde tu iPhone** al proveedor que hayas configurado (por ejemplo, NaN Builders, OpenAI, Anthropic o cualquier proveedor propio que configures como OpenRouter u Ollama). El tratamiento de esos datos por parte del proveedor se rige por su propia política de privacidad y términos de servicio.
- **Búsqueda web opcional**: si activas la pastilla **Web** en una conversación, la consulta de búsqueda se envía directamente desde tu iPhone al motor configurado (DuckDuckGo por defecto, o Tavily/Brave Search si introduces tu clave) y, cuando el modelo solicita leer un enlace (`fetch_url`), tu dispositivo descarga directamente esa página pública.

---

## Permisos del dispositivo

NaN Chat solo solicita los permisos estrictamente necesarios cuando usas la función correspondiente:

- **Cámara y Fotos**: únicamente si eliges adjuntar una foto o imagen a un mensaje.
- **Micrófono y Reconocimiento de voz**: únicamente si utilizas el dictado o el modo conversación por voz.
- **Face ID**: únicamente si activas el bloqueo biométrico en Ajustes.
- **Notificaciones locales**: únicamente si activas avisos locales al completarse una respuesta en segundo plano (no utiliza servidores push remotos).

---

## Eliminación de datos

Al almacenarse todo localmente, puedes eliminar conversaciones individuales, proyectos, recuerdos, historial de tokens o claves API en cualquier momento desde la propia aplicación, o borrar todos los datos desinstalando NaN Chat de tu iPhone.

---

## Contacto

Para cualquier consulta sobre privacidad o soporte, abre una incidencia en el repositorio oficial:  
https://github.com/686f6c61/ios-nan-chat/issues
