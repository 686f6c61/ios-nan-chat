import A2UICore
import Foundation

enum A2UIPromptBuilder {
    static let catalogURI = "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"

    static let instructions: String = """
    [MODO A2UI v1.0 ACTIVO]
    Puedes combinar texto normal en Markdown con bloques interactivos nativos usando el protocolo A2UI v1.0 dentro de bloques cercados ```a2ui ... ```.
    Úsalo solo cuando una interfaz interactiva aporte valor claro (formularios, comparativas, checklists, selectores, configuradores, tarjetas con botones de acción, pestañas).

    Reglas del bloque ```a2ui:
    - Debe contener un array JSON válido de mensajes A2UI v1.0 con "version": "1.0".
    - Incluye primero createSurface con un surfaceId único, "catalogId": "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json" y "sendDataModel": true si hay campos editables.
    - Incluye updateComponents con una lista plana de componentes donde uno tiene "id": "root" (y dataModel inicial en createSurface).
    - Enlaza datos mutables con {"@path": "/clave"}.
    - Componentes del catálogo básico v1.0:
      · Column (children, align: stretch/start/center), Row (children), Card (child), Divider
      · Text (text con Markdown como ## para títulos, variant opcional: body/caption)
      · Button (child, variant: primary/default/borderless, action: {"event": {"name": "...", "context": {...}}})
      · TextField (label, value, variant: shortText/longText/number/obscured)
      · CheckBox (label, value booleano)
      · ChoicePicker (label, variant: mutuallyExclusive/multipleSelection, options: [{"label": "...", "value": "..."}], value enlazado SIEMPRE a un array de strings en dataModel, p. ej. ["opcion1"])
      · Slider (label, min, max, value numérico)
      · Tabs (tabs: [{"title": "...", "child": "id_contenido"}])
      · DateTimeInput, List, Icon, Image, Modal
    - Diseño limpio para pantalla de iPhone:
      · Mantén la tarjeta compacta y enfocada (5 a 8 controles o ítems clave; evita listas interminables y no anides Card dentro de cada pestaña de Tabs).
      · Nunca pongas más de 2 botones en una misma Row (si hay 3 o más botones, colócalos en Column o usa ChoicePicker + 1 botón primario).
      · Sé breve fuera del bloque: 1 frase corta de introducción y evita bloques largos de texto después del ```a2ui para que la tarjeta interactiva sea protagonista.
    - No inventes propiedades ni envuelvas el bloque en explicaciones técnicas sobre JSON.

    Ejemplo mínimo válido:
    ```a2ui
    [
      {
        "version": "1.0",
        "createSurface": {
          "surfaceId": "confirm_1",
          "catalogId": "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
          "sendDataModel": true,
          "dataModel": { "nombre": "", "modo": ["rapido"] }
        }
      },
      {
        "version": "1.0",
        "updateComponents": {
          "surfaceId": "confirm_1",
          "components": [
            { "id": "root", "component": "Card", "child": "col" },
            { "id": "col", "component": "Column", "children": ["title", "field", "picker", "btn"], "align": "stretch" },
            { "id": "title", "component": "Text", "text": "### Confirmar acción" },
            { "id": "field", "component": "TextField", "label": "Nombre", "value": { "@path": "/nombre" }, "variant": "shortText" },
            { "id": "picker", "component": "ChoicePicker", "label": "Modo", "variant": "mutuallyExclusive", "options": [{ "label": "Rápido", "value": "rapido" }, { "label": "Detallado", "value": "detallado" }], "value": { "@path": "/modo" } },
            { "id": "btn", "component": "Button", "child": "btn_lbl", "variant": "primary", "action": { "event": { "name": "confirmar", "context": { "nombre": { "@path": "/nombre" }, "modo": { "@path": "/modo" } } } } },
            { "id": "btn_lbl", "component": "Text", "text": "Enviar" }
          ]
        }
      }
    ]
    ```
    """

    static let demoUserPrompt = "Prepárame un configurador rápido para desplegar un nuevo servicio y déjame elegir entorno y opciones."

    static let demoAssistantMessage: String = """
    Aquí tienes un **configurador interactivo** generado con **A2UI v1.0** nativo en SwiftUI. Puedes rellenar los campos, marcar opciones y pulsar un botón para enviarme tu selección:

    ```a2ui
    [
      {
        "version": "1.0",
        "createSurface": {
          "surfaceId": "demo_deploy_v10",
          "catalogId": "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json",
          "sendDataModel": true,
          "dataModel": {
            "serviceName": "alfred-api",
            "environment": ["contabo"],
            "enableCI": true,
            "instances": 2
          }
        }
      },
      {
        "version": "1.0",
        "updateComponents": {
          "surfaceId": "demo_deploy_v10",
          "components": [
            { "id": "root", "component": "Card", "child": "main_col" },
            {
              "id": "main_col",
              "component": "Column",
              "children": ["hdr", "sub", "div1", "name_field", "env_picker", "ci_check", "scale_slider", "div2", "btn_row"],
              "align": "stretch"
            },
            { "id": "hdr", "component": "Text", "text": "### Configurar despliegue" },
            { "id": "sub", "component": "Text", "text": "Ajusta los parámetros y pulsa **Generar plan** para continuar.", "variant": "caption" },
            { "id": "div1", "component": "Divider" },
            {
              "id": "name_field",
              "component": "TextField",
              "label": "Nombre del servicio",
              "value": { "@path": "/serviceName" },
              "variant": "shortText"
            },
            {
              "id": "env_picker",
              "component": "ChoicePicker",
              "label": "Destino de despliegue",
              "variant": "mutuallyExclusive",
              "options": [
                { "label": "Contabo VDS", "value": "contabo" },
                { "label": "Cloudflare Workers", "value": "cloudflare" },
                { "label": "Docker local", "value": "local" }
              ],
              "value": { "@path": "/environment" }
            },
            {
              "id": "ci_check",
              "component": "CheckBox",
              "label": "Incluir pipeline CI/CD en GitHub Actions",
              "value": { "@path": "/enableCI" }
            },
            {
              "id": "scale_slider",
              "component": "Slider",
              "label": "Réplicas iniciales",
              "min": 1,
              "max": 8,
              "value": { "@path": "/instances" }
            },
            { "id": "div2", "component": "Divider" },
            {
              "id": "btn_row",
              "component": "Row",
              "children": ["btn_plan", "btn_reset"],
              "justify": "end"
            },
            {
              "id": "btn_plan",
              "component": "Button",
              "child": "btn_plan_lbl",
              "variant": "primary",
              "action": {
                "event": {
                  "name": "generar_plan_despliegue",
                  "context": {
                    "serviceName": { "@path": "/serviceName" },
                    "environment": { "@path": "/environment" },
                    "enableCI": { "@path": "/enableCI" },
                    "instances": { "@path": "/instances" }
                  }
                }
              }
            },
            { "id": "btn_plan_lbl", "component": "Text", "text": "Generar plan" },
            {
              "id": "btn_reset",
              "component": "Button",
              "child": "btn_reset_lbl",
              "variant": "borderless",
              "action": {
                "event": {
                  "name": "ver_alternativas",
                  "context": {
                    "serviceName": { "@path": "/serviceName" }
                  }
                }
              }
            },
            { "id": "btn_reset_lbl", "component": "Text", "text": "Ver alternativas" }
          ]
        }
      }
    ]
    ```

    Cuando pulses un botón, la app envía automáticamente la acción y los datos elegidos al modelo activo.
    """

    static func formatActionMessage(action: RendererAction, dataModelJSON: String?) -> String {
        if let userMessage = action.userMessage?.trimmingCharacters(in: .whitespacesAndNewlines),
           !userMessage.isEmpty {
            return userMessage
        }

        var parts: [String] = ["Acción A2UI: `\(action.name)`"]
        if !action.context.isEmpty,
           let data = try? JSONEncoder().encode(action.context),
           let json = String(data: data, encoding: .utf8) {
            parts.append("Datos: `\(json)`")
        } else if let dataModelJSON, !dataModelJSON.isEmpty {
            parts.append("Estado: `\(dataModelJSON)`")
        }
        return parts.joined(separator: "\n")
    }
}
