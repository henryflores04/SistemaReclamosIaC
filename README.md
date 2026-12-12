# Sistema de Reclamos por Mensajería — infraestructura como código

Infraestructura en Terraform del proyecto del curso **Infraestructura como Código**
(UPAO). Reproduce el diagrama de arquitectura del informe: una plataforma web
serverless y orientada a eventos en AWS, región **us-east-1 (N. Virginia)**, con
CloudFront + S3, WAF, Cognito, API Gateway, cinco funciones Lambda dentro de una
VPC privada, SQS con DLQ, SNS, SES, DynamoDB, CloudWatch y AWS Backup.

El diagrama de referencia está en
[`docs/diagrama-arquitectura.png`](docs/diagrama-arquitectura.png) y el mapeo
componente por componente en [`docs/arquitectura.md`](docs/arquitectura.md).

> **Estado de verificación.** La pila se desplegó completa en `us-east-1`
> (134 recursos, `terraform plan` sin cambios) y se probaron la API y las
> notificaciones de punta a punta. Después se destruyó para evitar costos; el
> estado remoto se conserva, así que se puede volver a desplegar con
> `terraform apply`.

---

## 1. Cómo está organizado

Cada bloque del diagrama es un módulo, y `main.tf` los conecta en el mismo orden
en que se lee la figura (de izquierda a derecha):

```
Ciudadano → CloudFront/S3 → WAF → API Gateway → Lambda (VPC)
          → SQS → Lambda Procesamiento → DynamoDB
          → Lambda ControlPlazos → SNS → Lambda Notificaciones → SES
          → CloudWatch (alarmas) → SNS → Lambda Notificaciones
```

```
sistema-reclamos-iac/
├── main.tf                  # ensamblaje del diagrama
├── versions.tf              # Terraform >= 1.9, AWS ~> 5.40, archive ~> 2.4
├── providers.tf             # región principal + alias us-east-1 (WAF CloudFront) + alias dr (backup)
├── variables.tf             # límites de los RNF (300 peticiones/IP, 30 días de logs, etc.)
├── locals.tf                # prefijo de nombres y etiquetas comunes
├── outputs.tf               # URL de la API, dominio del sitio, cola, tabla, alarmas…
├── terraform.tfvars.example # plantilla de variables
├── backend.tf.example       # plantilla del estado remoto (S3 + DynamoDB)
├── bootstrap/               # bucket de estado y tabla de bloqueo (se aplica una sola vez)
├── modules/
│   ├── network/             # VPC 10.0.0.0/16, subredes A/B, sg-lambda, sg-vpce, VPC endpoints
│   ├── security/            # llave KMS y CloudTrail multi-región
│   ├── data/                # DynamoDB tabla-reclamos (PITR, cifrado, 2 índices)
│   ├── messaging/           # SQS cola-reclamos + DLQ, tema SNS, identidad SES
│   ├── auth/                # Cognito User Pool, cliente web y grupo gestores
│   ├── compute/             # las 5 Lambdas, sus roles IAM y sus log groups
│   ├── api/                 # API Gateway, authorizer de Cognito, rutas, stage y CORS
│   ├── waf/                 # Web ACL para CloudFront (us-east-1) y para la API
│   ├── edge/                # bucket S3 privado + distribución CloudFront con OAC
│   ├── observability/       # alarmas de RNF-08/RNF-10 y tablero
│   └── backup/              # AWS Backup diario + bóveda en la región de desastre
├── src/
│   ├── frontend/index.html  # sitio estático que publica CloudFront
│   └── functions/<nombre>/index.py   # código de las cinco funciones
├── docs/
│   ├── arquitectura.md      # diagrama → módulo → recursos → RNF
│   └── diagrama-arquitectura.png
└── .github/workflows/terraform.yml
```

## 2. Requisitos

- Terraform 1.9 o superior.
- Una cuenta de AWS y credenciales con permisos de administración para el
  primer despliegue (el curso no incluye la cuenta).
- Región principal `us-east-1`. El WAF de CloudFront y el certificado por
  defecto se crean en `us-east-1`; la bóveda de respaldo, en `dr_region`.

## 3. Puesta en marcha

### Paso 0 — Configurar la identidad y las credenciales

Todo lo anterior a este paso se puede revisar sin AWS; desde acá se necesita la
cuenta. Antes de ejecutar cualquier comando, confirma quién eres:

```bash
aws sts get-caller-identity
```

### Paso 1 — Variables

```bash
cp terraform.tfvars.example terraform.tfvars
# edita ses_sender_identity (remitente de SES), support_email (alarmas)
# y budget_email (alerta de presupuesto mensual de 10 USD por defecto)
```

### Paso 2 — Crear el estado remoto (una sola vez)

```bash
cd bootstrap
terraform init
terraform apply
```

Copia lo que imprime `terraform output backend_snippet` y pégalo en
`backend.tf` (plantilla en `backend.tf.example`). El estado remoto evita que dos
personas apliquen cambios a la vez y permite revisar el `plan` en el pipeline
(RNF-12).

### Paso 3 — Revisar el plan y aplicar

```bash
terraform init
terraform fmt -recursive   # ordena el formato antes del primer commit
terraform validate         # no necesita credenciales
terraform plan -out=plan.tfplan
terraform apply plan.tfplan
```

### Paso 4 — Publicar el frontend

El sitio se sube como objeto de S3 y CloudFront lo sirve. Después del `apply`:

```bash
terraform output frontend_url
terraform output api_url
```

Reemplaza `API_URL` en `src/frontend/index.html` por el valor de `api_url`,
vuelve a aplicar (`terraform apply`) y, si el `index.html` ya estaba en caché,
invalida la distribución:

```bash
aws cloudfront create-invalidation \
  --distribution-id "$(terraform output -raw distribution_id)" \
  --paths "/index.html"
```

### Paso 5 — Verificación funcional

Cuando la cuenta esté configurada y el `apply` haya terminado:

1. Crear un ciudadano en Cognito y un usuario del grupo `gestores`.
2. `POST {api_url}/reclamos` con el token del ciudadano → 201 con código
   `REC-…`.
3. `GET {api_url}/reclamos?codigo=REC-…` → el reclamo en estado `REGISTRADO`.
4. `GET {api_url}/reportes` con el token de un ciudadano → 403; con el del
   gestor → 200.
5. Revisar el tablero de CloudWatch (`terraform output dashboard_url`).

## 4. Decisiones que conviene conocer

- **Dos Web ACL de WAF.** Los Web ACL de alcance `CLOUDFRONT` solo pueden
  crearse en `us-east-1`, mientras que el que protege el stage de API Gateway es
  regional (`us-east-1`). El diagrama muestra un único bloque WAF asociado a los
  dos; en Terraform son dos recursos con las mismas reglas (RNF-04).
- **Sin NAT ni Internet Gateway.** Las Lambdas solo salen por VPC endpoints
  (SQS, SNS y SES de tipo Interface; DynamoDB de tipo Gateway). Por eso
  `sg-lambda` solo permite TCP 443 hacia `sg-vpce` y una regla UDP 53 hacia el
  resolver de la VPC, necesaria para resolver los nombres privados de los
  endpoints (RNF-05).
- **Idempotencia en Procesamiento.** La escritura usa
  `attribute_not_exists(codigo)` y el mapeo SQS informa fallos mensaje por
  mensaje (`ReportBatchItemFailures`), que es lo que evita duplicados y
  reintentos completos del lote (RNF-07).
- **Autorización por grupo.** El authorizer de Cognito valida el JWT en
  API Gateway (401 sin token válido) y la función `reportes` revisa el claim
  `cognito:groups` para devolver 403 a un ciudadano (RNF-03).
- **Respaldos.** PITR cubre los últimos 35 días dentro de la región; AWS Backup
  hace una copia diaria a la bóveda de `dr_region`, que es lo que cubre la
  pérdida de la región completa (RNF-11).
- **Alarmas.** CloudWatch no invoca Lambdas directamente: cada alarma publica en
  `tema-notificaciones` y Lambda Notificaciones envía el correo. Es la flecha
  naranja del diagrama, implementada con SNS (RNF-10).

## 5. Costos a vigilar

- VPC Interface Endpoints: se cobran por hora **y por zona**; hay tres
  servicios y dos zonas de disponibilidad.
- WAF: dos Web ACL, reglas administradas y solicitudes procesadas.
- CloudFront, SES y CloudWatch: consumo real; las alarmas son gratuitas.
- DynamoDB en modo bajo demanda y AWS Backup: se cobran por uso y por GB
  almacenado 35 días.
- `terraform destroy` borra la tabla con `deletion_protection_enabled = true`:
  hay que desactivar esa protección a mano antes de destruir.

## 6. Limitaciones conocidas (pendientes)

- El `API_URL` del frontend se reemplaza a mano (no hay paso de build).
- SES empieza en *sandbox*: solo envía a correos verificados hasta que AWS
  apruebe el acceso de producción.
- No hay dominio propio ni certificado ACM; CloudFront usa su dominio y
  certificado por defecto.
- Los handlers de `src/functions/` son una implementación de referencia
  mínima, pensada para completarse en el curso; no están probados contra AWS.
- El pipeline de GitHub Actions solo valida (`fmt`/`validate`): no hay
  despliegue automático todavía.
- El VPC endpoint de SES usa el nombre de servicio `email` de `us-east-1`. Si
  la región no ofreciera ese endpoint, ajusta `vpce_services.ses` en
  [`modules/network/main.tf`](modules/network/main.tf).

## 7. Plan de recuperación (RNF-11)

1. Comprobar el alcance del incidente con AWS Health Dashboard y CloudWatch.
2. Restaurar `tabla-reclamos` desde la bóveda `…-vault-reclamos` de la región
   principal con PITR (pérdida máxima de 5 minutos).
3. Si se perdió la región completa: desplegar la misma pila en otra región,
   cambiando solo `region` (y dejando `dr_region` apuntando al sitio anterior),
   y restaurar la copia desde la bóveda `…-vault-reclamos-dr`.
4. Actualizar el origen de la API en el frontend y publicar de nuevo.

El objetivo es volver en 4 horas o menos, con una pérdida máxima de 24 horas de
datos (RNF-11).

## 8. Comandos útiles

```bash
terraform fmt -recursive          # formato
terraform validate                # sintaxis y referencias
terraform plan -out=plan.tfplan   # siempre revisar el plan antes del apply
terraform output                  # URL de la API, sitio, cola, tabla, alarmas
```
