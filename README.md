# Plataforma académica de inferencia IA en GCP

Repositorio inicial de **Terraform** y **GitHub Actions** que representa una arquitectura para recibir solicitudes desde Jira, procesarlas de forma asíncrona y ejecutar inferencia en Google Cloud.

> **Importante:** este es un ejercicio académico. No se ha desplegado, probado contra un proyecto GCP ni asociado a información interna de ninguna organización.

## 1. Arquitectura representada

```mermaid
flowchart LR
    Jira[Jira Automation] -->|HTTPS + API key| Gateway[API Gateway]
    Gateway --> Receiver[Cloud Run Receiver]
    Receiver -->|Crea la tarea antes del 202| Tasks[Cloud Tasks]
    Tasks -->|OIDC| Inference[Cloud Run FastAPI + GPU L4]
    Receiver --> Firestore[(Firestore)]
    Inference --> Firestore
    Inference --> Storage[(Cloud Storage)]
    Inference --> Secret[Secret Manager]
    Inference -->|REST API| Jira
    Receiver --> VPC[VPC + Direct VPC Egress]
    Inference --> VPC
    VPC --> NAT[Cloud NAT]
```

### Flujo principal

1. **Jira** envía una solicitud HTTPS con una API key.
2. **API Gateway** valida la key y reenvía la petición al Receiver.
3. **Cloud Run Receiver** valida el mensaje y crea una tarea en Cloud Tasks.
4. El Receiver devuelve `202 Accepted` únicamente después de crear la tarea.
5. **Cloud Tasks** invoca el servicio FastAPI usando OIDC.
6. **Cloud Run con GPU** ejecutaría el modelo de IA.
7. **Firestore** conserva estado e idempotencia y **Cloud Storage** guarda el resultado.
8. **Secret Manager** representa el almacenamiento seguro del token utilizado para responder a Jira.

## 2. Estructura sencilla del repositorio

```text
gcp-ai-inference-academico/
├── .github/
│   └── workflows/
│       └── terraform.yml
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   ├── terraform.tfvars.example
│   └── openapi.yaml.tftpl
├── .gitignore
├── README.md
└── USO_IA.md
```

### ¿Por qué se utiliza esta estructura?

- **`terraform/`** concentra toda la infraestructura para que un estudiante pueda seguirla sin navegar entre numerosos módulos.
- **`main.tf`** agrupa los servicios por secciones comentadas: APIs, red, identidades, datos, Cloud Run, IAM, Gateway y observabilidad.
- **`variables.tf`** evita escribir valores concretos dentro del código.
- **`terraform.tfvars.example`** muestra qué datos se necesitarían sin publicar credenciales ni valores reales.
- **`openapi.yaml.tftpl`** define el endpoint que API Gateway expondría a Jira.
- **`.github/workflows/terraform.yml`** muestra una pipeline de validación y un despliegue manual opcional.
- **`USO_IA.md`** responde de forma separada al requisito del profesor sobre uso de inteligencia artificial.

Esta organización reduce la entrega a **10 archivos** y evita módulos, entornos, aplicaciones de ejemplo, runbooks y controles de producción que no son necesarios para una primera práctica.

## 3. Recursos definidos en Terraform

El ejemplo incluye de forma representativa:

- APIs necesarias del proyecto.
- VPC, subnet, Private Google Access, Cloud Router y Cloud NAT.
- Cuentas de servicio separadas para Gateway, Receiver, Cloud Tasks e inferencia.
- API Gateway y API key.
- Cloud Run Receiver.
- Cloud Tasks con límites de despacho y reintentos.
- Cloud Run de inferencia con GPU NVIDIA L4 como configuración inicial.
- Firestore, Cloud Storage y Secret Manager.
- Permisos IAM básicos entre los componentes.
- Dashboard sencillo de Cloud Monitoring.
- Presupuesto opcional, solo si se informa una cuenta de facturación.

Los valores de **GPU L4, 4 vCPU, 32 GiB, concurrencia 1 y máximo 5 instancias** son parámetros iniciales de la práctica; no se presentan como un dimensionamiento definitivo.

## 4. Herramientas de la pipeline

| Herramienta | Función en el proyecto |
|---|---|
| **GitHub** | Alojar y versionar el repositorio. |
| **GitHub Actions** | Ejecutar automáticamente los controles de Terraform. |
| **Terraform** | Describir la infraestructura de GCP como código. |
| **HashiCorp Setup Terraform** | Instalar Terraform dentro del runner de GitHub. |
| **Google Auth Action** | Autenticarse en GCP solo si se ejecutara el despliegue manual. |
| **Google Cloud Provider** | Crear los recursos definidos desde Terraform. |

### Funcionamiento de la pipeline

- En cada `push` o `pull request`, ejecuta:
  - `terraform fmt -check`
  - `terraform init -backend=false`
  - `terraform validate`
- El botón **Run workflow** permite marcar opcionalmente `Ejecutar terraform apply`.
- El despliegue está **desactivado por defecto** y requeriría configurar previamente un proyecto GCP y secretos de GitHub.

Por tanto, la pipeline demuestra el flujo técnico solicitado, pero esta entrega **no afirma ni presupone que la infraestructura haya sido desplegada**.

## 5. Cómo revisar el proyecto localmente

Si se tiene Terraform instalado:

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
terraform init -backend=false
terraform fmt -check
terraform validate
```

`terraform validate` revisa la estructura del código. Un `plan` o `apply` real requeriría credenciales, APIs, facturación, cuota de GPU e imágenes de contenedor existentes.

## 6. Cómo subirlo a GitHub

### Opción A: desde la página web

1. Entre en [GitHub](https://github.com/) y seleccione **New repository**.
2. Use un nombre como `gcp-ai-inference-academico`.
3. Seleccione **Public** o **Private** según lo indicado por el profesor.
4. No añada otro README, porque este ZIP ya lo contiene.
5. Cree el repositorio.
6. Descomprima el ZIP y cargue su contenido mediante **Add file → Upload files**.
7. Confirme con un mensaje como `Entrega inicial Terraform GCP`.

### Opción B: con Git

```bash
git init
git add .
git commit -m "Entrega inicial Terraform GCP"
git branch -M main
git remote add origin https://github.com/USUARIO/gcp-ai-inference-academico.git
git push -u origin main
```

Sustituya `USUARIO` por su usuario u organización de GitHub.

## 7. Configuración opcional para ejecutar la pipeline

La validación no necesita secretos. El despliegue manual necesitaría:

### Secrets de GitHub

- `GCP_CREDENTIALS`: JSON de una cuenta de servicio de laboratorio.

### Variables de GitHub

- `GCP_PROJECT_ID`
- `GCP_REGION`
- `RECEIVER_IMAGE`
- `INFERENCE_IMAGE`
- `BILLING_ACCOUNT_ID` — opcional.

Para una solución real sería preferible usar **Workload Identity Federation** en lugar de una clave JSON. Se omite aquí para mantener el ejercicio comprensible y centrado en los conceptos iniciales.

## 8. Límites del entregable

- No se ha ejecutado `terraform plan` ni `terraform apply` contra GCP.
- No se incluye una aplicación FastAPI ni un modelo, porque el objetivo de esta entrega es representar infraestructura y pipeline.
- Las imágenes de Cloud Run se reciben como variables.
- El modelo abierto, la cuantización, la licencia y las necesidades reales de VRAM deben decidirse antes de un despliegue.
- Las cuotas, permisos, costes, regiones compatibles y nombres globalmente únicos deben revisarse en un proyecto real.

## 9. Uso de inteligencia artificial

El prompt empleado, las correcciones propuestas y las decisiones tomadas están documentados en [USO_IA.md](USO_IA.md).
