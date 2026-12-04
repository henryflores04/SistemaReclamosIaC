"""Lambda Notificaciones — envía los correos del sistema (5.15 del informe).

Recibe de SNS dos tipos de mensaje: los avisos de plazo que publica
ControlPlazos y las alarmas de CloudWatch. Arma el correo y lo envía por SES
con esperas crecientes entre reintentos; si aun así falla, la alarma de errores
de Lambda avisa al equipo de soporte (RNF-10).
"""

import json
import os
import time

import boto3
from botocore.exceptions import ClientError

ses = boto3.client("sesv2")

REMITENTE = os.environ["REMITENTE"]
CONFIGURACION = os.environ.get("CONFIGURACION", "")
INTENTOS = 3


def lambda_handler(event, context):
    enviados = 0

    for registro in event.get("Records", []):
        mensaje = json.loads(registro["Sns"]["Message"])
        asunto, cuerpo, destinatarios = _correo(mensaje)
        for destinatario in destinatarios:
            _enviar(destinatario, asunto, cuerpo)
            enviados += 1

    return {"statusCode": 200, "body": json.dumps({"correos_enviados": enviados})}


def _correo(mensaje):
    """Traduce el mensaje de SNS a (asunto, cuerpo, destinatarios)."""
    if mensaje.get("tipo") == "plazo_por_vencer":
        asunto = "Su reclamo " + mensaje["codigo"] + " está por vencer"
        cuerpo = (
            "El reclamo {codigo} tiene plazo hasta el {fecha}.\n\n"
            "Ingrese al portal para revisar su estado.\n"
        ).format(codigo=mensaje["codigo"], fecha=mensaje["fecha_vencimiento"])
        return asunto, cuerpo, _destinatarios(mensaje)


    estado = mensaje.get("NewStateValue", "ALARMA")
    asunto = "[{estado}] {nombre}".format(
        estado=estado, nombre=mensaje.get("AlarmName", "Alarma de CloudWatch")
    )
    cuerpo = mensaje.get("NewStateReason", json.dumps(mensaje, ensure_ascii=False))
    return asunto, cuerpo, _destinatarios(mensaje)


def _destinatarios(mensaje):

    return mensaje.get("destinatarios") or [REMITENTE]


def _enviar(destinatario, asunto, cuerpo):
    parametros = {
        "FromEmailAddress": REMITENTE,
        "Destination": {"ToAddresses": [destinatario]},
        "Content": {
            "Simple": {
                "Subject": {"Data": asunto, "Charset": "UTF-8"},
                "Body": {"Text": {"Data": cuerpo, "Charset": "UTF-8"}},
            }
        },
    }
    if CONFIGURACION:
        parametros["ConfigurationSetName"] = CONFIGURACION

    espera = 1
    for intento in range(1, INTENTOS + 1):
        try:
            ses.send_email(**parametros)
            return
        except ClientError:
            if intento == INTENTOS:
                raise
            time.sleep(espera)
            espera *= 2
