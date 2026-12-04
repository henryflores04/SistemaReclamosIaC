"""Lambda Procesamiento — consume cola-reclamos (5.11 del informe).

La escritura es condicional (`attribute_not_exists`) para que un mensaje que
SQS entregue dos veces no cree un duplicado (RNF-07). Devuelve
ReportBatchItemFailures, así un error no obliga a repetir todo el lote.
"""

import json
import os
from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

dynamodb = boto3.resource("dynamodb")
TABLA = dynamodb.Table(os.environ["TABLA"])


def lambda_handler(event, context):
    fallidos = []

    for registro in event.get("Records", []):
        try:
            _guardar(json.loads(registro["body"]))
        except Exception:
            fallidos.append({"itemIdentifier": registro["messageId"]})

    return {"batchItemFailures": fallidos}


def _guardar(reclamo):
    ahora = datetime.now(timezone.utc).isoformat()
    item = dict(reclamo)
    item["actualizado_en"] = ahora
    item["historial"] = [{"estado": item.get("estado", "REGISTRADO"), "fecha": ahora}]

    try:
        TABLA.put_item(Item=item, ConditionExpression="attribute_not_exists(codigo)")
    except ClientError as error:
        if error.response["Error"]["Code"] == "ConditionalCheckFailedException":
            return
        raise
