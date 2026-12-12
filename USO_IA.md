# Uso de inteligencia artificial

## Prompt utilizado

> Actúa como arquitecto de Google Cloud y Terraform. A partir de una arquitectura académica que integra Jira, API Gateway, Cloud Run, Cloud Tasks, un backend FastAPI con GPU, Firestore, Cloud Storage, Secret Manager y una VPC con salida controlada, crea un repositorio sencillo para una primera práctica. Incluye Terraform, una pipeline de GitHub Actions, documentación Markdown para GitHub y ejemplos de variables. No uses información interna, no incluyas secretos y no afirmes que la solución fue desplegada. Explica la estructura, las herramientas y cualquier corrección de arquitectura sugerida.

## Correcciones sugeridas por la IA

| Tema | Observación de la IA | Decisión tomada |
|---|---|---|
| **API key** | Una API key no debe describirse como autenticación fuerte de extremo a extremo. | Se mantiene por la limitación de Jira, pero solo en la entrada; dentro de GCP se representan cuentas de servicio e IAM. |
| **Respuesta HTTP 202** | No debe enviarse antes de aceptar de forma duradera el trabajo. | Se documenta que el Receiver crea primero la tarea y después devuelve `202 Accepted`. |
| **Idempotencia** | `ticket_id + action` puede repetir eventos legítimos. | Se propone usar un `request_id` o `event_id` independiente y guardar su estado en Firestore. |
| **Secreto de Jira** | Incluir el valor en Terraform lo dejaría en el estado. | Terraform crea únicamente el contenedor del secreto; el valor no forma parte del repositorio. |
| **GPU y capacidad** | L4, 4 vCPU, 32 GiB y 5 instancias no son requisitos universales. | Se conservan como valores iniciales configurables y no como dimensionamiento definitivo. |
| **Complejidad del repositorio** | La primera versión incluía estructura y controles propios de un proyecto más avanzado. | Se redujo a 10 archivos, un solo directorio Terraform y una única pipeline. |
| **Despliegue** | No se debe afirmar que una plantilla fue desplegada si no existe ambiente GCP. | La documentación indica expresamente que solo se realizaron comprobaciones locales de estructura. |

## Papel de la IA y decisión final

La inteligencia artificial se utilizó como apoyo para:

- Ordenar la estructura del repositorio.
- Proponer recursos Terraform representativos.
- Revisar coherencia entre la arquitectura y la pipeline.
- Detectar afirmaciones o supuestos que debían aclararse.
- Simplificar la entrega para adecuarla al nivel inicial del proyecto.

La decisión final fue mantener los elementos centrales de la arquitectura, eliminar complejidad de producción y presentar las limitaciones de forma transparente. La revisión humana sigue siendo necesaria antes de utilizar el código en un proyecto real.
