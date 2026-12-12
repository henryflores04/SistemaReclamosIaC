# Arquitectura: del diagrama al código

El diagrama del informe ([`diagrama-arquitectura.png`](diagrama-arquitectura.png))
es la referencia. Esta página dice, elemento por elemento, dónde está cada cosa
en Terraform.

## 1. Mapa del diagrama

| # | Elemento de la Figura 1 | Módulo | Recursos principales | Atributo / RNF |
|---|---|---|---|---|
| 1 | Ciudadano (navegador) | `edge` | `aws_s3_object` (sitio estático) | RNF-02 |
| 2 | Amazon CloudFront | `edge` | `aws_cloudfront_distribution`, `aws_cloudfront_origin_access_control`, políticas de caché administradas | RNF-02 |
| 3 | AWS WAF v2 | `waf` + `api` | `aws_wafv2_web_acl` (CLOUDFRONT y REGIONAL), `aws_wafv2_web_acl_association` | RNF-04 |
| 4 | Amazon S3 (sitio estático) | `edge` | bucket privado, SSE-KMS, versionado, bucket policy solo-CloudFront | RNF-05 |
| 5 | Amazon Cognito | `auth` | `aws_cognito_user_pool`, `aws_cognito_user_pool_client`, `aws_cognito_user_group.gestores` | RNF-03 |
| 6 | Amazon API Gateway | `api` | REST API, authorizer de Cognito, 5 rutas, stage con throttling, CORS, WAF | RNF-03, RNF-08, RNF-09 |
| 7 | VPC `vpc-reclamos` + AZ-01/AZ-02 | `network` | VPC 10.0.0.0/16, subredes 10.0.1.0/24 y 10.0.2.0/24, `sg-lambda`, `sg-vpce`, 3 Interface Endpoints + 1 Gateway Endpoint | RNF-02, RNF-05 |
| 8 | Lambda Reclamos | `compute` | `aws_lambda_function.this["reclamos"]` + rol con `sqs:SendMessage` | RNF-01 |
| 9 | Lambda Reportes | `compute` | `aws_lambda_function.this["reportes"]` + rol de solo lectura | RNF-03 |
| 10 | Lambda ControlPlazos | `compute` | `aws_lambda_function.this["control_plazos"]` + rol con `sns:Publish` | RNF-01 |
| 11 | Amazon SQS `cola-reclamos` + DLQ | `messaging` | `aws_sqs_queue.reclamos` (visibilidad 60 s, `maxReceiveCount = 3`), `aws_sqs_queue.dlq` | RNF-01, RNF-07 |
| 12 | Lambda Procesamiento | `compute` | función + `aws_lambda_event_source_mapping` con `ReportBatchItemFailures` | RNF-07 |
| 13 | Amazon DynamoDB `tabla-reclamos` | `data` | tabla, PITR, SSE-KMS, índices `estado-index` y `vencimiento-index` | RNF-07, RNF-11 |
| 14 | Amazon CloudWatch | `observability` | 4 alarmas fijas + una por función, tablero | RNF-10 |
| 15 | Amazon SNS `tema-notificaciones` | `messaging` | `aws_sns_topic` + suscripción a Lambda (en `main.tf`) | RNF-10 |
| 16 | Lambda Notificaciones | `compute` | función + rol con `ses:SendEmail` | RNF-10 |
| 17 | Amazon SES | `messaging` | `aws_sesv2_email_identity`, `aws_sesv2_configuration_set` | RNF-10 |

### Elementos del 5.17 (configurados pero no dibujados)

| Elemento | Módulo | Recursos |
|---|---|---|
| Security groups `sg-lambda` / `sg-vpce` | `network` | `aws_security_group`, reglas de 443 y DNS interno |
| VPC endpoints | `network` | `aws_vpc_endpoint` (SQS, SNS, SES, DynamoDB) |
| Roles IAM por función | `compute` | 5 `aws_iam_role` + 5 `aws_iam_role_policy` + `AWSLambdaVPCAccessExecutionRole` |
| AWS KMS | `security` | `aws_kms_key` con política para Logs, CloudTrail, Backup y CloudFront |
| AWS CloudTrail | `security` | trail multi-región + bucket con retención de 90 días |
| Terraform y GitHub Actions | raíz + `.github/workflows/terraform.yml` | estado remoto en S3, validación en cada push |
| AWS Backup | `backup` | bóveda primaria, bóveda DR, plan diario con copia entre regiones |

## 2. Flujo de un reclamo

1. El ciudadano abre `https://<distribución>.cloudfront.net`; CloudFront sirve
   `index.html` desde el bucket S3 privado (OAC). Todo pasa por el WAF de
   CloudFront.
2. Inicia sesión en Cognito y obtiene su JWT.
3. `POST /reclamos` llega a API Gateway, que valida el token con el authorizer
   y aplica el límite de peticiones antes de invocar Lambda Reclamos.
4. Lambda Reclamos valida el cuerpo, genera el código y publica el mensaje en
   `cola-reclamos`. Si SQS falla responde 503 y no entrega código.
5. Lambda Procesamiento consume la cola por lotes y guarda el reclamo en
   DynamoDB con escritura condicional (idempotente). Lo que falla tres veces va
   a la DLQ y dispara la alarma.
6. El ciudadano consulta con `GET /reclamos?codigo=…`; el gestor obtiene
   `GET /reportes` y `GET /plazos` (403 para ciudadanos).
7. `POST /plazos/revision` ejecuta ControlPlazos: marca los reclamos por vencer
   y publica en SNS; Notificaciones arma el correo y lo envía por SES.
8. CloudWatch recibe logs y métricas; si una alarma se activa, publica en el
   mismo tema SNS y Notificaciones avisa al equipo de soporte.

## 3. Trazabilidad de los requerimientos no funcionales

| RNF | Dónde se cumple en el código |
|---|---|
| RNF-01 (no perder reclamos) | `messaging`: cola + DLQ con reintentos; `compute`: Reclamos responde 503 si SQS falla |
| RNF-02 (99.9 % de disponibilidad) | `network`: dos subredes/AZ y endpoints en ambas; `edge`: CloudFront; `api`: stage regional |
| RNF-03 (JWT y roles) | `auth` + `api`: authorizer de Cognito; `compute/reportes`: 403 por `cognito:groups` |
| RNF-04 (WAF y 300 peticiones/IP) | `waf`: grupos administrados + regla por IP; `api`: asociación al stage |
| RNF-05 (TLS, KMS, sin salida a internet) | `network`: subredes sin NAT, `sg-lambda` solo 443; `security`: KMS; `edge`/`data`/`messaging`: cifrado |
| RNF-06 (trazabilidad y auditoría) | `security`: CloudTrail multi-región con 90 días; `compute`: log groups de 30 días |
| RNF-07 (idempotencia) | `compute/procesamiento`: `attribute_not_exists` + `ReportBatchItemFailures` |
| RNF-08 (rendimiento y p95) | `observability`: alarma de latencia p95; `api`: throttling y métricas |
| RNF-09 (picos de 6 000 usuarios) | `api`: throttling del stage; `messaging`: la cola absorbe el exceso (429, nunca 5xx) |
| RNF-10 (observabilidad y avisos) | `observability`: alarmas 5xx, latencia, errores de Lambda y DLQ; `messaging` + `main.tf`: SNS → Notificaciones |
| RNF-11 (recuperación) | `data`: PITR; `backup`: plan diario con copia a `dr_region`; README §7: plan de recuperación |
| RNF-12 (todo como código) | todo el repositorio; estado remoto con bloqueo y CI que valida en cada push |

## 4. Convenciones

- Todos los nombres llevan el prefijo `sistema-reclamos-dev-` (`project_name` +
  `environment`). Las etiquetas `Name` conservan el nombre del diagrama
  (`vpc-reclamos`, `cola-reclamos`, `tabla-reclamos`, `tema-notificaciones`)
  para poder rastrearlos en la consola.
- Los `default_tags` del proveedor agregan `Project`, `Environment`, `Course` y
  `ManagedBy` a todos los recursos; ningún módulo repite etiquetas comunes.
- Un módulo por bloque del diagrama, con `main.tf`, `variables.tf` y
  `outputs.tf`. `main.tf` de la raíz es el único lugar donde se conectan.

## 5. Diferencias entre el informe y el código

Estas diferencias son decisiones de implementación, no cambios al diseño:

1. **WAF**: el diagrama dibuja un bloque asociado a CloudFront y a la API. En
   AWS, un Web ACL de alcance `CLOUDFRONT` solo existe en `us-east-1` y no puede
   asociarse a un stage regional; por eso son dos Web ACL con las mismas reglas.
2. **Zonas del diagrama**: el dibujo agrupa las Lambdas de entrada en AZ-01 y la
   capa de datos en AZ-02. El código configura las cinco funciones con las dos
   subredes, tal como aclara el punto 5.6 del informe.
3. **Alarmas**: CloudWatch no invoca una Lambda directamente; cada alarma
   publica en `tema-notificaciones` y Notificaciones envía el correo.
4. **EventBridge**: el informe lo menciona como bus central, pero no aparece en
   la Figura 1 ni en la lista del 5.17. El flujo dibujado se resuelve con SQS y
   SNS; si se quiere el bus de eventos, el lugar natural es agregar reglas en
   `messaging` y pasar a EventBridge el disparo de Procesamiento.
5. **Revisión diaria de plazos**: el informe comenta una revisión automática a
   las 08:00, pero el diagrama solo muestra ControlPlazos invocado desde la API.
   El código expone `POST /plazos/revision`. Si se quiere la revisión diaria,
   se agrega un `aws_scheduler_schedule` (o una regla de EventBridge) que la
   invoque a esa hora.
