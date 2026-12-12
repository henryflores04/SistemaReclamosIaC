# Prueba de notificaciones (SES)

## Objetivo

Comprobar el camino `SNS tema-notificaciones -> Lambda Notificaciones -> SES` que
corresponde al RNF-10, sin pasar por la API.

## Ejecución

1. Publicación del mensaje en el tema:

   ```bash
   aws sns publish \
     --topic-arn arn:aws:sns:us-east-1:384648803897:sistema-reclamos-dev-tema-notificaciones \
     --subject "Plazo por vencer" \
     --message file://sns-msg.json \
     --region us-east-1
   ```

   Contenido del mensaje:

   ```json
   {"tipo":"plazo_por_vencer","codigo":"REC-DEMO0001","dni":"00000000",
    "fecha_vencimiento":"2026-12-15","destinatarios":["wfloresj1@upao.edu.pe"]}
   ```

2. Revisión de los logs de la función:

   ```bash
   aws logs filter-log-events \
     --log-group-name /aws/lambda/sistema-reclamos-dev-notificaciones \
     --region us-east-1
   ```

3. Métricas de SES en CloudWatch (namespace `AWS/SES`).

## Resultados

| Comprobación | Resultado |
|---|---|
| Invocación de Lambda Notificaciones | correcta, 199 ms, sin errores |
| Entrega de SES (`Delivery`) | 1 |
| Remitente | identidad verificada `wfloresj1@upao.edu.pe` |
| Configuration set | `sistema-reclamos-dev-correos` |

## Problemas encontrados durante la prueba

1. El JSON enviado desde PowerShell llegó con las comillas escapadas
   (`{\"tipo\":...}`), así que la función no pudo parsearlo. Se resolvió enviando
   el mensaje con `--message file://...`.
2. La política IAM de Notificaciones solo permitía `ses:SendEmail` sobre la
   identidad. Al enviar con `ConfigurationSetName`, SES exige permiso también
   sobre el configuration set. Se agregó su ARN a la política.

## Conclusión

El camino de notificaciones funciona de punta a punta dentro de la VPC, usando el
VPC endpoint de SES y sin salida a internet, tal como pide el RNF-05. La cuenta
está en modo sandbox, así que por ahora solo entrega a direcciones verificadas.
