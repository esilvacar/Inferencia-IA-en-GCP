# Uso de inteligencia artificial

## Prompt utilizado

> Actúa como arquitecto de Google Cloud y Terraform. Con base en esta arquitectura diseñada que integra Jira, API Gateway, Cloud Run, Cloud Tasks, un backend FastAPI con GPU, Firestore, Cloud Storage, Secret Manager y una VPC con salida controlada, quisiera subirlo o crearlo como un repositorio en Github para que se vea profesional. Incluye Terraform, una pipeline de GitHub Actions, documentación Markdown para GitHub y ejemplos de variables. No afirmes que la solución fue desplegada. Explica la estructura y las herramientas. Puntualmente para el proyecto se me solicita cumplir con lo siguiente: Contenido del repositorio y explicar el porque de la estructura de archivos utilizada y los productos o software que utiliza el pipeline. No deseo nada complicado, sino apegado a lo solicitado, ya que es un proyecto relativamente pequeño y en mi caso es mi primera vez con GCP y TERRAFORM y deseo entender el resultado. Ten presente mi interés de entender, validar y cerrar cada decisión de momento no requiero un entregable muy avanzado. Importante, esto lo presentaré a Arnau pero no lo desplegaré, esto no me lo evalúan pero no tengo ambiente para desplegar. Te anexo el archivo final de arquitectura elaborado para que tengas conocimiento del diseño establecido para realizar la implementación y ya quedó en firme, por lo cual no requiero que realices validaciones de este, ya que fue entregado al profesor en el primer entregable, asume que todo está correctamente planteado.

## Correcciones sugeridas por la IA

| Tema | Observación de la IA  | Decisión tomada |
|---|---|---|
| **API key** | Una API key no debe describirse como autenticación fuerte de extremo a extremo. | Se mantiene por la limitación de Jira, pero solo en la entrada; dentro de GCP se representan cuentas de servicio e IAM. |
| **Respuesta HTTP 202** | No debe enviarse antes de aceptar de forma duradera el trabajo. | Se documenta que el Receiver crea primero la tarea y después devuelve `202 Accepted`. |
| **Idempotencia** | `ticket_id + action` puede repetir eventos legítimos. | Se propone usar un `request_id` o `event_id` independiente y guardar su estado en Firestore. |
| **Secreto de Jira** | Incluir el valor en Terraform lo dejaría en el estado. | Terraform crea únicamente el contenedor del secreto; el valor no forma parte del repositorio. |
| **GPU y capacidad** | L4, 4 vCPU, 32 GiB y 5 instancias no son requisitos universales. | Se conservan como valores iniciales configurables y no como dimensionamiento definitivo. |
| **Complejidad del repositorio** | La primera versión incluía estructura y controles propios de un proyecto muy avanzado. | Se redujo a un resultado mas entendible, un solo directorio Terraform y una única pipeline. |
| **Despliegue** | No se debe afirmar que una plantilla fue desplegada si no existe ambiente GCP. | La documentación indica expresamente que solo se realizaron comprobaciones locales de estructura. |

## Papel de la IA y decisión final

La inteligencia artificial se utilizó como apoyo para:

- Ordenar la estructura del repositorio.
- Proponer recursos Terraform representativos.
- Revisar coherencia entre la arquitectura y la pipeline.
- Detectar afirmaciones o supuestos que debían aclararse.
- Simplificar la entrega para adecuarla al nivel inicial del proyecto.

La decisión final fue mantener los elementos centrales de la arquitectura, eliminar complejidad de producción y presentar las limitaciones de forma transparente. La revisión de los ARQUITECTOS sigue siendo necesaria antes de utilizar el código en un proyecto real.
