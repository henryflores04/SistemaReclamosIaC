# Despliegue en us-east-1

## Inventario

| Recurso | Valor |
|---|---|
| Recursos gestionados | 134 |
| API | https://rjpgjkj9mj.execute-api.us-east-1.amazonaws.com/prod |
| Frontend (CloudFront) | https://d1bbnywig8nl8j.cloudfront.net |
| Cognito User Pool | us-east-1_q1D3ppwOv |
| Cognito Client | 7nq2gic4kuv9mp28nk74r520bv |
| Tabla | sistema-reclamos-dev-tabla-reclamos |
| Cola | https://sqs.us-east-1.amazonaws.com/384648803897/sistema-reclamos-dev-cola-reclamos |
| Bóvedas de respaldo | sistema-reclamos-dev-vault-reclamos (us-east-1) y -dr (us-west-2) |
| Buckets | frontend y CloudTrail, ambos con el sufijo de la región |
| Alarmas | 9 |

## Cómo volver a desplegar

```bash
export AWS_PROFILE=reclamos
aws sso login --profile reclamos
cd sistema-reclamos-iac
terraform init
terraform plan -out plan.tfplan
terraform apply plan.tfplan
```

Después:

1. `terraform output api_url` y `terraform output frontend_url`.
2. Verificar que `src/frontend/index.html` tenga la URL de la API vigente (cambia
   el id de la API en cada recreación).
3. Invalidar CloudFront:

   ```bash
   aws cloudfront create-invalidation --distribution-id <id> --paths "/*"
   ```

4. Recrear los usuarios de prueba en Cognito si se necesita la demostración.
5. Volver a verificar el correo en SES: la identidad se borra con la
   infraestructura, así que hay que confirmar el enlace otra vez antes de enviar
   avisos.

## Cierre

La infraestructura se destruyó para evitar costos una vez verificadas las
pruebas de API y notificaciones. El estado remoto se conserva en S3
(`sistema-reclamos-tfstate-384648803897`), así que el redespliegue es inmediato.
