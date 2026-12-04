"""Lambda ControlPlazos — vigilancia de plazos (5.9 del informe).

Busca los reclamos cuyo plazo está por vencer y publica un aviso en
tema-notificaciones. Cada reclamo alertado queda marcado con `alerta_enviada`,
así que si la función se ejecuta dos veces no se envían avisos duplicados.
"""

import json
import os
from datetime import date, timedelta

import boto3
from boto3.dynamodb.conditions import Attr

dynamodb = boto3.resource("dynamodb")
sns = boto3.client("sns")

TABLA = dynamodb.Table(os.environ["TABLA"])
TEMA_ARN = os.environ["TEMA_ARN"]
DIAS_AVISO = int(os.environ.get("DIAS_AVISO", "2"))


def lambda_handler(event, context):
    limite = (date.today() + timedelta(days=DIAS_AVISO)).isoformat()

    pendientes = TABLA.scan(
        FilterExpression=Attr("fecha_vencimiento").lte(limite)
        & Attr("alerta_enviada").ne(True)
    ).get("Items", [])

    enviados = 0
    for reclamo in pendientes:
        sns.publish(
            TopicArn=TEMA_ARN,
            Subject="Plazo por vencer",
            Message=json.dumps(
                {
                    "tipo": "plazo_por_vencer",
                    "codigo": reclamo["codigo"],
                    "dni": reclamo.get("dni"),
                    "fecha_vencimiento": reclamo["fecha_vencimiento"],
                }
            ),
        )
        TABLA.update_item(
            Key={"codigo": reclamo["codigo"]},
            UpdateExpression="SET alerta_enviada = :true",
            ExpressionAttributeValues={":true": True},
        )
        enviados += 1

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"avisos_enviados": enviados}),
    }
