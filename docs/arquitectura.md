# Arquitectura: del diagrama al cÃ³digo

El diagrama del informe ([`diagrama-arquitectura.png`](diagrama-arquitectura.png))
es la referencia. Esta pÃ¡gina dice, elemento por elemento, dÃ³nde estÃ¡ cada cosa
en Terraform.

## 1. Mapa del diagrama

| # | Elemento de la Figura 1 | MÃ³dulo | Recursos principales | Atributo / RNF |
|---|---|---|---|---|
| 1 | Ciudadano (navegador) | `edge` | `aws_s3_object` (sitio estÃ¡tico) | RNF-02 |
| 2 | Amazon CloudFront | `edge` | `aws_cloudfront_distribution`, `aws_cloudfront_origin_access_control`, polÃ­ticas de cachÃ© administradas | RNF-02 |
| 3 | AWS WAF v2 | `waf` + `api` | `aws_wafv2_web_acl` (CLOUDFRONT y REGIONAL), `aws_wafv2_web_acl_association` | RNF-04 |
| 4 | Amazon S3 (sitio estÃ¡tico) | `edge` | bucket privado, SSE-KMS, versionado, bucket policy solo-CloudFront | RNF-05 |
| 5 | Amazon Cognito | `auth` | `aws_cognito_user_pool`, `aws_cognito_user_pool_client`, `aws_cognito_user_group.gestores` | RNF-03 |
| 6 | Amazon API Gateway | `api` | REST API, authorizer de Cognito, 5 rutas, stage con throttling, CORS, WAF | RNF-03, RNF-08, RNF-09 |
| 7 | VPC `vpc-reclamos` + AZ-01/AZ-02 | `network` | VPC 10.0.0.0/16, subredes 10.0.1.0/24 y 10.0.2.0/24, `sg-lambda`, `sg-vpce`, 3 Interface Endpoints + 1 Gateway Endpoint | RNF-02, RNF-05 |
| 8 | Lambda Reclamos | `compute` | `aws_lambda_function.this["reclamos"]` + rol con `sqs:SendMessage` | RNF-01 |
| 9 | Lambda Reportes | `compute` | `aws_lambda_function.this["reportes"]` + rol de solo lectura | RNF-03 |
| 10 | Lambda ControlPlazos | `compute` | `aws_lambda_function.this["control_plazos"]` + rol con `sns:Publish` | RNF-01 |
| 11 | Amazon SQS `cola-reclamos` + DLQ | `messaging` | `aws_sqs_queue.reclamos` (visibilidad 60 s, `maxReceiveCount = 3`), `aws_sqs_queue.dlq` | RNF-01, RNF-07 |
| 12 | Lambda Procesamiento | `compute` | funciÃ³n + `aws_lambda_event_source_mapping` con `ReportBatchItemFailures` | RNF-07 |
| 13 | Amazon DynamoDB `tabla-reclamos` | `data` | tabla, PITR, SSE-KMS, Ã­ndices `estado-index` y `vencimiento-index` | RNF-07, RNF-11 |
| 14 | Amazon CloudWatch | `observability` | 4 alarmas fijas + una por funciÃ³n, tablero | RNF-10 |
| 15 | Amazon SNS `tema-notificaciones` | `messaging` | `aws_sns_topic` + suscripciÃ³n a Lambda (en `main.tf`) | RNF-10 |
| 16 | Lambda Notificaciones | `compute` | funciÃ³n + rol con `ses:SendEmail` | RNF-10 |
| 17 | Amazon SES | `messaging` | `aws_sesv2_email_identity`, `aws_sesv2_configuration_set` | RNF-10 |

### Elementos del 5.17 (configurados pero no dibujados)

| Elemento | MÃ³dulo | Recursos |
|---|---|---|
| Security groups `sg-lambda` / `sg-vpce` | `network` | `aws_security_group`, reglas de 443 y DNS interno |
| VPC endpoints | `network` | `aws_vpc_endpoint` (SQS, SNS, SES, DynamoDB) |
| Roles IAM por funciÃ³n | `compute` | 5 `aws_iam_role` + 5 `aws_iam_role_policy` + `AWSLambdaVPCAccessExecutionRole` |
| AWS KMS | `security` | `aws_kms_key` con polÃ­tica para Logs, CloudTrail, Backup y CloudFront |
| AWS CloudTrail | `security` | trail multi-regiÃ³n + bucket con retenciÃ³n de 90 dÃ­as |
| Terraform y GitHub Actions | raÃ­z + `.github/workflows/terraform.yml` | estado remoto en S3, validaciÃ³n en cada push |
| AWS Backup | `backup` | bÃ³veda primaria, bÃ³veda DR, plan diario con copia entre regiones |

## 2. Flujo de un reclamo

1. El ciudadano abre `https://<distribuciÃ³n>.cloudfront.net`; CloudFront sirve
   `index.html` desde el bucket S3 privado (OAC). Todo pasa por el WAF de
   CloudFront.
2. Inicia sesiÃ³n en Cognito y obtiene su JWT.
3. `POST /reclamos` llega a API Gateway, que valida el token con el authorizer
   y aplica el lÃ­mite de peticiones antes de invocar Lambda Reclamos.
4. Lambda Reclamos valida el cuerpo, genera el cÃ³digo y publica el mensaje en
   `cola-reclamos`. Si SQS falla responde 503 y no entrega cÃ³digo.
5. Lambda Procesamiento consume la cola por lotes y guarda el reclamo en
   DynamoDB con escritura condicional (idempotente). Lo que falla tres veces va
   a la DLQ y dispara la alarma.
6. El ciudadano consulta con `GET /reclamos?codigo=â€¦`; el gestor obtiene
   `GET /reportes` y `GET /plazos` (403 para ciudadanos).
7. `POST /plazos/revision` ejecuta ControlPlazos: marca los reclamos por vencer
   y publica en SNS; Notificaciones arma el correo y lo envÃ­a por SES.
8. CloudWatch recibe logs y mÃ©tricas; si una alarma se activa, publica en el
   mismo tema SNS y Notificaciones avisa al equipo de soporte.

## 3. Trazabilidad de los requerimientos no funcionales

| RNF | DÃ³nde se cumple en el cÃ³digo |
|---|---|
| RNF-01 (no perder reclamos) | `messaging`: cola + DLQ con reintentos; `compute`: Reclamos responde 503 si SQS falla |
| RNF-02 (99.9 % de disponibilidad) | `network`: dos subredes/AZ y endpoints en ambas; `edge`: CloudFront; `api`: stage regional |
| RNF-03 (JWT y roles) | `auth` + `api`: authorizer de Cognito; `compute/reportes`: 403 por `cognito:groups` |
| RNF-04 (WAF y 300 peticiones/IP) | `waf`: grupos administrados + regla por IP; `api`: asociaciÃ³n al stage |
| RNF-05 (TLS, KMS, sin salida a internet) | `network`: subredes sin NAT, `sg-lambda` solo 443; `security`: KMS; `edge`/`data`/`messaging`: cifrado |
| RNF-06 (trazabilidad y auditorÃ­a) | `security`: CloudTrail multi-regiÃ³n con 90 dÃ­as; `compute`: log groups de 30 dÃ­as |
| RNF-07 (idempotencia) | `compute/procesamiento`: `attribute_not_exists` + `ReportBatchItemFailures` |
| RNF-08 (rendimiento y p95) | `observability`: alarma de latencia p95; `api`: throttling y mÃ©tricas |
| RNF-09 (picos de 6 000 usuarios) | `api`: throttling del stage; `messaging`: la cola absorbe el exceso (429, nunca 5xx) |
| RNF-10 (observabilidad y avisos) | `observability`: alarmas 5xx, latencia, errores de Lambda y DLQ; `messaging` + `main.tf`: SNS â†’ Notificaciones |
| RNF-11 (recuperaciÃ³n) | `data`: PITR; `backup`: plan diario con copia a `dr_region`; README Â§7: plan de recuperaciÃ³n |
| RNF-12 (todo como cÃ³digo) | todo el repositorio; estado remoto con bloqueo y CI que valida en cada push |

## 4. Convenciones

- Todos los nombres llevan el prefijo `sistema-reclamos-dev-` (`project_name` +
  `environment`). Las etiquetas `Name` conservan el nombre del diagrama
  (`vpc-reclamos`, `cola-reclamos`, `tabla-reclamos`, `tema-notificaciones`)
  para poder rastrearlos en la consola.
- Los `default_tags` del proveedor agregan `Project`, `Environment`, `Course` y
  `ManagedBy` a todos los recursos; ningÃºn mÃ³dulo repite etiquetas comunes.
- Un mÃ³dulo por bloque del diagrama, con `main.tf`, `variables.tf` y
  `outputs.tf`. `main.tf` de la raÃ­z es el Ãºnico lugar donde se conectan.

## 5. Diferencias entre el informe y el cÃ³digo

Estas diferencias son decisiones de implementaciÃ³n, no cambios al diseÃ±o:

1. **WAF**: el diagrama dibuja un bloque asociado a CloudFront y a la API. En
   AWS, un Web ACL de alcance `CLOUDFRONT` solo existe en `us-east-1` y no puede
   asociarse a un stage regional; por eso son dos Web ACL con las mismas reglas.
2. **Zonas del diagrama**: el dibujo agrupa las Lambdas de entrada en AZ-01 y la
   capa de datos en AZ-02. El cÃ³digo configura las cinco funciones con las dos
   subredes, tal como aclara el punto 5.6 del informe.
3. **Alarmas**: CloudWatch no invoca una Lambda directamente; cada alarma
   publica en `tema-notificaciones` y Notificaciones envÃ­a el correo.
4. **EventBridge**: el informe lo menciona como bus central, pero no aparece en
   la Figura 1 ni en la lista del 5.17. El flujo dibujado se resuelve con SQS y
   SNS; si se quiere el bus de eventos, el lugar natural es agregar reglas en
   `messaging` y pasar a EventBridge el disparo de Procesamiento.
5. **RevisiÃ³n diaria de plazos**: el informe comenta una revisiÃ³n automÃ¡tica a
   las 08:00, pero el diagrama solo muestra ControlPlazos invocado desde la API.
   El cÃ³digo expone `POST /plazos/revision`. Si se quiere la revisiÃ³n diaria,
   se agrega un `aws_scheduler_schedule` (o una regla de EventBridge) que la
   invoque a esa hora.
