"""Service API 

- POST /api/events       : reçoit une mesure
- GET  /api/measurements : renvoie les dernières mesures enregistrées dans MongoDB
- GET  /api/alerts       : renvoie les dernières mesures anormales
- GET  /api/health       : vérifie que l'API répond
"""
import json
import os

import pika
from flask import Flask, jsonify, request
from pymongo import DESCENDING, MongoClient

RABBITMQ_HOST = os.getenv("RABBITMQ_HOST", "localhost")
RABBITMQ_USER = os.getenv("RABBITMQ_USER", "guest")
RABBITMQ_PASSWORD = os.getenv("RABBITMQ_PASSWORD", "guest")
EXCHANGE = os.getenv("RABBITMQ_EXCHANGE", "emiot")
MONGO_URL = os.getenv("MONGO_URL", "mongodb://localhost:27017/")
MONGO_DB = os.getenv("MONGO_DB", "emiot")

TYPES = {"temperature", "humidity", "air_quality"}
CHAMPS = {"sensor_id", "type", "value", "unit", "timestamp"}

app = Flask(__name__)
mongo = MongoClient(MONGO_URL)
measurements = mongo[MONGO_DB]["measurements"]


def publier(evenement):
    """Publie l'évènement brut dans l'exchange topic, clé sensor_raw.<type>."""
    credentials = pika.PlainCredentials(RABBITMQ_USER, RABBITMQ_PASSWORD)
    connexion = pika.BlockingConnection(
        pika.ConnectionParameters(host=RABBITMQ_HOST, credentials=credentials)
    )
    canal = connexion.channel()
    canal.exchange_declare(exchange=EXCHANGE, exchange_type="topic", durable=True)
    canal.basic_publish(
        exchange=EXCHANGE,
        routing_key=f"sensor_raw.{evenement['type']}",
        body=json.dumps(evenement),
        properties=pika.BasicProperties(content_type="application/json", delivery_mode=2),
    )
    connexion.close()


@app.post("/api/events")
def recevoir_evenement():
    evenement = request.get_json(silent=True)
    if not isinstance(evenement, dict):
        return jsonify(error="Le corps doit être un objet JSON"), 400

    manquants = CHAMPS - evenement.keys()
    if manquants:
        return jsonify(error=f"Champs manquants : {sorted(manquants)}"), 400
    if evenement["type"] not in TYPES:
        return jsonify(error=f"Type inconnu, attendu : {sorted(TYPES)}"), 400
    if not isinstance(evenement["value"], (int, float)):
        return jsonify(error="value doit être un nombre"), 400

    evenement = {champ: evenement[champ] for champ in CHAMPS}
    publier(evenement)
    return jsonify(status="accepted", event=evenement), 202


def lire(filtre):
    limite = min(int(request.args.get("limit", 50)), 500)
    type_ = request.args.get("type")
    if type_:
        filtre["type"] = type_
    curseur = measurements.find(filtre, {"_id": 0}).sort("timestamp", DESCENDING).limit(limite)
    return jsonify(list(curseur))


@app.get("/api/measurements")
def lister_mesures():
    return lire({})


@app.get("/api/alerts")
def lister_alertes():
    return lire({"anomaly": True})


@app.get("/api/health")
def sante():
    return jsonify(status="ok")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", 5000)))
