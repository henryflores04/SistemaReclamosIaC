"""Lambda Reclamos — atiende POST /reclamos (5.7 del informe).

Valida la entrada, genera el código del reclamo y lo deja en cola-reclamos.
Si la cola no acepta el mensaje, responde 503 y no entrega ningún código
(RNF-01): el ciudadano nunca recibe un código de un reclamo que no quedó
encolado, y el frontend sabe que debe reintentar.
"""

import json
import os
import uuid
from datetime import datetime, timedelta, timezone

import boto3

sqs = boto3.client("sqs")

COLA_URL = os.environ["COLA_URL"]
DIAS_PLAZO = int(os.environ.get("DIAS_PLAZO", "15"))
CAMPOS_OBLIGATORIOS = ("dni", "asunto", "descripcion")


def lambda_handler(event, context):
    try:
        cuerpo = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return _respuesta(400, {"error": "El cuerpo no es un JSON válido"})

    faltantes = [campo for campo in CAMPOS_OBLIGATORIOS if not str(cuerpo.get(campo, "")).strip()]
    if faltantes:
        return _respuesta(400, {"error": "Faltan campos: " + ", ".join(faltantes)})

    codigo = "REC-" + uuid.uuid4().hex[:10].upper()
    ahora = datetime.now(timezone.utc)
    reclamo = {
        "codigo": codigo,
        "dni": cuerpo["dni"],
        "asunto": cuerpo["asunto"],
        "descripcion": cuerpo["descripcion"],
        "estado": "REGISTRADO",
        "registrado_en": ahora.isoformat(),
        "fecha_vencimiento": (ahora + timedelta(days=DIAS_PLAZO)).date().isoformat(),
    }

    try:
        sqs.send_message(QueueUrl=COLA_URL, MessageBody=json.dumps(reclamo))
    except Exception:
        return _respuesta(503, {"error": "No se pudo registrar el reclamo; vuelva a intentarlo"})

    return _respuesta(201, {"codigo": codigo, "estado": "REGISTRADO"})


def _respuesta(codigo_http, cuerpo):
    return {
        "statusCode": codigo_http,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(cuerpo, ensure_ascii=False),
    }
