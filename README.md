# Sistema de Reclamos por MensajerÃ­a â€” infraestructura como cÃ³digo

Infraestructura en Terraform del proyecto del curso **Infraestructura como CÃ³digo**
(UPAO). Reproduce el diagrama de arquitectura del informe: una plataforma web
serverless y orientada a eventos en AWS, regiÃ³n **us-east-1 (SÃ£o Paulo)**, con
CloudFront + S3, WAF, Cognito, API Gateway, cinco funciones Lambda dentro de una
VPC privada, SQS con DLQ, SNS, SES, DynamoDB, CloudWatch y AWS Backup.

El diagrama de referencia estÃ¡ en
[`docs/diagrama-arquitectura.png`](docs/diagrama-arquitectura.png) y el mapeo
componente por componente en [`docs/arquitectura.md`](docs/arquitectura.md).

> **Estado de verificaciÃ³n.** `terraform init`, `terraform validate` y
> `terraform plan` se ejecutaron contra la cuenta del curso: el plan da 131
> recursos y ningÃºn error. **No** se ejecutÃ³ `terraform apply`: la infraestructura
> todavÃ­a no estÃ¡ desplegada.

---

## 1. CÃ³mo estÃ¡ organizado

Cada bloque del diagrama es un mÃ³dulo, y `main.tf` los conecta en el mismo orden
en que se lee la figura (de izquierda a derecha):

```
Ciudadano â†’ CloudFront/S3 â†’ WAF â†’ API Gateway â†’ Lambda (VPC)
          â†’ SQS â†’ Lambda Procesamiento â†’ DynamoDB
          â†’ Lambda ControlPlazos â†’ SNS â†’ Lambda Notificaciones â†’ SES
          â†’ CloudWatch (alarmas) â†’ SNS â†’ Lambda Notificaciones
```

```
sistema-reclamos-iac/
â”œâ”€â”€ main.tf                  # ensamblaje del diagrama
â”œâ”€â”€ versions.tf              # Terraform >= 1.9, AWS ~> 5.40, archive ~> 2.4
â”œâ”€â”€ providers.tf             # regiÃ³n principal + alias us-east-1 (WAF CloudFront) + alias dr (backup)
â”œâ”€â”€ variables.tf             # lÃ­mites de los RNF (300 peticiones/IP, 30 dÃ­as de logs, etc.)
â”œâ”€â”€ locals.tf                # prefijo de nombres y etiquetas comunes
â”œâ”€â”€ outputs.tf               # URL de la API, dominio del sitio, cola, tabla, alarmasâ€¦
â”œâ”€â”€ terraform.tfvars.example # plantilla de variables
â”œâ”€â”€ backend.tf.example       # plantilla del estado remoto (S3 + DynamoDB)
â”œâ”€â”€ bootstrap/               # bucket de estado y tabla de bloqueo (se aplica una sola vez)
â”œâ”€â”€ modules/
â”‚   â”œâ”€â”€ network/             # VPC 10.0.0.0/16, subredes A/B, sg-lambda, sg-vpce, VPC endpoints
â”‚   â”œâ”€â”€ security/            # llave KMS y CloudTrail multi-regiÃ³n
â”‚   â”œâ”€â”€ data/                # DynamoDB tabla-reclamos (PITR, cifrado, 2 Ã­ndices)
â”‚   â”œâ”€â”€ messaging/           # SQS cola-reclamos + DLQ, tema SNS, identidad SES
â”‚   â”œâ”€â”€ auth/                # Cognito User Pool, cliente web y grupo gestores
â”‚   â”œâ”€â”€ compute/             # las 5 Lambdas, sus roles IAM y sus log groups
â”‚   â”œâ”€â”€ api/                 # API Gateway, authorizer de Cognito, rutas, stage y CORS
â”‚   â”œâ”€â”€ waf/                 # Web ACL para CloudFront (us-east-1) y para la API
â”‚   â”œâ”€â”€ edge/                # bucket S3 privado + distribuciÃ³n CloudFront con OAC
â”‚   â”œâ”€â”€ observability/       # alarmas de RNF-08/RNF-10 y tablero
â”‚   â””â”€â”€ backup/              # AWS Backup diario + bÃ³veda en la regiÃ³n de desastre
â”œâ”€â”€ src/
â”‚   â”œâ”€â”€ frontend/index.html  # sitio estÃ¡tico que publica CloudFront
â”‚   â””â”€â”€ functions/<nombre>/index.py   # cÃ³digo de las cinco funciones
â”œâ”€â”€ docs/
â”‚   â”œâ”€â”€ arquitectura.md      # diagrama â†’ mÃ³dulo â†’ recursos â†’ RNF
â”‚   â””â”€â”€ diagrama-arquitectura.png
â””â”€â”€ .github/workflows/terraform.yml
```

## 2. Requisitos

- Terraform 1.9 o superior.
- Una cuenta de AWS y credenciales con permisos de administraciÃ³n para el
  primer despliegue (el curso no incluye la cuenta).
- RegiÃ³n principal `us-east-1`. El WAF de CloudFront y el certificado por
  defecto se crean en `us-east-1`; la bÃ³veda de respaldo, en `dr_region`.

## 3. Puesta en marcha

### Paso 0 â€” Configurar la identidad y las credenciales

Todo lo anterior a este paso se puede revisar sin AWS; desde acÃ¡ se necesita la
cuenta. Antes de ejecutar cualquier comando, confirma quiÃ©n eres:

```bash
aws sts get-caller-identity
```

### Paso 1 â€” Variables

```bash
cp terraform.tfvars.example terraform.tfvars
# edita ses_sender_identity (remitente de SES), support_email (alarmas)
# y budget_email (alerta de presupuesto mensual de 10 USD por defecto)
```

### Paso 2 â€” Crear el estado remoto (una sola vez)

```bash
cd bootstrap
terraform init
terraform apply
```

Copia lo que imprime `terraform output backend_snippet` y pÃ©galo en
`backend.tf` (plantilla en `backend.tf.example`). El estado remoto evita que dos
personas apliquen cambios a la vez y permite revisar el `plan` en el pipeline
(RNF-12).

### Paso 3 â€” Revisar el plan y aplicar

```bash
terraform init
terraform fmt -recursive   # ordena el formato antes del primer commit
terraform validate         # no necesita credenciales
terraform plan -out=plan.tfplan
terraform apply plan.tfplan
```

### Paso 4 â€” Publicar el frontend

El sitio se sube como objeto de S3 y CloudFront lo sirve. DespuÃ©s del `apply`:

```bash
terraform output frontend_url
terraform output api_url
```

Reemplaza `API_URL` en `src/frontend/index.html` por el valor de `api_url`,
vuelve a aplicar (`terraform apply`) y, si el `index.html` ya estaba en cachÃ©,
invalida la distribuciÃ³n:

```bash
aws cloudfront create-invalidation \
  --distribution-id "$(terraform output -raw distribution_id)" \
  --paths "/index.html"
```

### Paso 5 â€” VerificaciÃ³n funcional

Cuando la cuenta estÃ© configurada y el `apply` haya terminado:

1. Crear un ciudadano en Cognito y un usuario del grupo `gestores`.
2. `POST {api_url}/reclamos` con el token del ciudadano â†’ 201 con cÃ³digo
   `REC-â€¦`.
3. `GET {api_url}/reclamos?codigo=REC-â€¦` â†’ el reclamo en estado `REGISTRADO`.
4. `GET {api_url}/reportes` con el token de un ciudadano â†’ 403; con el del
   gestor â†’ 200.
5. Revisar el tablero de CloudWatch (`terraform output dashboard_url`).

## 4. Decisiones que conviene conocer

- **Dos Web ACL de WAF.** Los Web ACL de alcance `CLOUDFRONT` solo pueden
  crearse en `us-east-1`, mientras que el que protege el stage de API Gateway es
  regional (`us-east-1`). El diagrama muestra un Ãºnico bloque WAF asociado a los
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
- **AutorizaciÃ³n por grupo.** El authorizer de Cognito valida el JWT en
  API Gateway (401 sin token vÃ¡lido) y la funciÃ³n `reportes` revisa el claim
  `cognito:groups` para devolver 403 a un ciudadano (RNF-03).
- **Respaldos.** PITR cubre los Ãºltimos 35 dÃ­as dentro de la regiÃ³n; AWS Backup
  hace una copia diaria a la bÃ³veda de `dr_region`, que es lo que cubre la
  pÃ©rdida de la regiÃ³n completa (RNF-11).
- **Alarmas.** CloudWatch no invoca Lambdas directamente: cada alarma publica en
  `tema-notificaciones` y Lambda Notificaciones envÃ­a el correo. Es la flecha
  naranja del diagrama, implementada con SNS (RNF-10).

## 5. Costos a vigilar

- VPC Interface Endpoints: se cobran por hora **y por zona**; hay tres
  servicios y dos zonas de disponibilidad.
- WAF: dos Web ACL, reglas administradas y solicitudes procesadas.
- CloudFront, SES y CloudWatch: consumo real; las alarmas son gratuitas.
- DynamoDB en modo bajo demanda y AWS Backup: se cobran por uso y por GB
  almacenado 35 dÃ­as.
- `terraform destroy` borra la tabla con `deletion_protection_enabled = true`:
  hay que desactivar esa protecciÃ³n a mano antes de destruir.

## 6. Limitaciones conocidas (pendientes)

- El `API_URL` del frontend se reemplaza a mano (no hay paso de build).
- SES empieza en *sandbox*: solo envÃ­a a correos verificados hasta que AWS
  apruebe el acceso de producciÃ³n.
- No hay dominio propio ni certificado ACM; CloudFront usa su dominio y
  certificado por defecto.
- Los handlers de `src/functions/` son una implementaciÃ³n de referencia
  mÃ­nima, pensada para completarse en el curso; no estÃ¡n probados contra AWS.
- El pipeline de GitHub Actions solo valida (`fmt`/`validate`): no hay
  despliegue automÃ¡tico todavÃ­a.
- El VPC endpoint de SES usa el nombre de servicio `email` de `us-east-1`. Si
  la regiÃ³n no ofreciera ese endpoint, ajusta `vpce_services.ses` en
  [`modules/network/main.tf`](modules/network/main.tf).

## 7. Plan de recuperaciÃ³n (RNF-11)

1. Comprobar el alcance del incidente con AWS Health Dashboard y CloudWatch.
2. Restaurar `tabla-reclamos` desde la bÃ³veda `â€¦-vault-reclamos` de la regiÃ³n
   principal con PITR (pÃ©rdida mÃ¡xima de 5 minutos).
3. Si se perdiÃ³ la regiÃ³n completa: desplegar la misma pila en otra regiÃ³n,
   cambiando solo `region` (y dejando `dr_region` apuntando al sitio anterior),
   y restaurar la copia desde la bÃ³veda `â€¦-vault-reclamos-dr`.
4. Actualizar el origen de la API en el frontend y publicar de nuevo.

El objetivo es volver en 4 horas o menos, con una pÃ©rdida mÃ¡xima de 24 horas de
datos (RNF-11).

## 8. Comandos Ãºtiles

```bash
terraform fmt -recursive          # formato
terraform validate                # sintaxis y referencias
terraform plan -out=plan.tfplan   # siempre revisar el plan antes del apply
terraform output                  # URL de la API, sitio, cola, tabla, alarmas
```
