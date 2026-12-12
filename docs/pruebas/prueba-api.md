# Prueba funcional de la API

## Objetivo

Validar el camino completo del registro de un reclamo y los controles de acceso:
Cognito -> API Gateway -> Lambda -> SQS -> Lambda Procesamiento -> DynamoDB, y la
distinción entre ciudadano y gestor (RNF-01, RNF-03, RNF-07).

## Preparación

Usuarios de prueba creados con la API de administración de Cognito (el client
habilita `ALLOW_ADMIN_USER_PASSWORD_AUTH` solo para este tipo de pruebas):

```bash
aws cognito-idp admin-create-user --user-pool-id us-east-1_q1D3ppwOv \
  --username ciudadano.demo@example.com --message-action SUPPRESS \
  --user-attributes Name=email,Value=ciudadano.demo@example.com Name=email_verified,Value=true

aws cognito-idp admin-set-user-password --user-pool-id us-east-1_q1D3ppwOv \
  --username <id> --password <clave> --permanent
```

El usuario gestor se agrega además al grupo `gestores`.

Token de acceso:

```bash
aws cognito-idp admin-initiate-auth --user-pool-id us-east-1_q1D3ppwOv \
  --client-id 7nq2gic4kuv9mp28nk74r520bv --auth-flow ADMIN_USER_PASSWORD_AUTH \
  --auth-parameters USERNAME=<usuario>,PASSWORD=<clave>
```

## Casos probados

| Caso | Esperado | Obtenido |
|---|---|---|
| `POST /reclamos` con token de ciudadano | 201 y código | 201, `REC-AB09EA7944` |
| `POST /reclamos` sin token | 401 | 401 |
| `GET /reclamos?codigo=REC-AB09EA7944` con token | 200 con el reclamo | 200, estado `REGISTRADO` |
| `GET /reportes` con token de ciudadano | 403 | 403 |
| `GET /reportes` con token de gestor | 200 | 200 |

El reclamo llegó a DynamoDB con su historial y su fecha de vencimiento
(15 días después del registro):

```json
{"codigo":"REC-AB09EA7944","estado":"REGISTRADO","fecha_vencimiento":"2026-12-27",
 "historial":[{"estado":"REGISTRADO","fecha":"2026-12-12T05:12:24.352400+00:00"}]}
```

## Cola y DLQ

Después del procesamiento:

| Cola | Mensajes visibles |
|---|---|
| `cola-reclamos` | 0 |
| `cola-reclamos-dlq` | 0 |

## Observaciones

- El consumidor de SQS tardó unos 15 segundos en procesar el mensaje; el
  `POST` respondió antes, que es justamente el desacoplamiento que busca RNF-01.
- Los usuarios de prueba (`ciudadano.demo@example.com`, `gestor.demo@example.com`)
  quedan creados para la demostración; conviene eliminarlos al terminar.
