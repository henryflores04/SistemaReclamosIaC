"""Lambda Reportes — consultas de solo lectura (5.8 del informe).

GET /reclamos?codigo=...   → el ciudadano consulta su reclamo por código.
GET /reportes?estado=...   → listado para el gestor (solo grupo gestores).

La función no escribe nada: si falla, ningún reclamo se ve afectado.
"""

import json
import os
from decimal import Decimal

import boto3
from boto3.dynamodb.conditions import Key

dynamodb = boto3.resource("dynamodb")
TABLA = dynamodb.Table(os.environ["TABLA"])

GESTORES = "gestores"


def lambda_handler(event, context):
    grupos = _grupos(event)

    if event.get("resource", "").endswith("/reportes"):
        if GESTORES not in grupos:
            return _respuesta(403, {"error": "Solo el personal de la entidad puede ver reportes"})
        return _listado(event)

    return _detalle(event)


def _detalle(event):
    parametros = event.get("queryStringParameters") or {}
    codigo = parametros.get("codigo")
    if not codigo:
        return _respuesta(400, {"error": "Falta el parámetro codigo"})

    item = TABLA.get_item(Key={"codigo": codigo}).get("Item")
    if item is None:
        return _respuesta(404, {"error": "Reclamo no encontrado"})

    return _respuesta(200, _json(item))


def _listado(event):
    parametros = event.get("queryStringParameters") or {}
    estado = parametros.get("estado")

    if estado:
        resultado = TABLA.query(
            IndexName="estado-index",
            KeyConditionExpression=Key("estado").eq(estado),
        )
    else:
        resultado = TABLA.scan()

    items = resultado.get("Items", [])
    return _respuesta(200, {"total": len(items), "items": _json(items)})


def _grupos(event):
    """Grupos de Cognito del token ya validado por API Gateway."""
    claims = (
        event.get("requestContext", {})
        .get("authorizer", {})
        .get("claims", {})
    )
    return claims.get("cognito:groups", "")


def _json(valor):
    """DynamoDB devuelve Decimal, que json no puede serializar."""
    if isinstance(valor, list):
        return [_json(v) for v in valor]
    if isinstance(valor, dict):
        return {k: _json(v) for k, v in valor.items()}
    if isinstance(valor, Decimal):
        return int(valor) if valor == valor.to_integral_value() else float(valor)
    return valor


def _respuesta(codigo_http, cuerpo):
    return {
        "statusCode": codigo_http,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(cuerpo, ensure_ascii=False),
    }
