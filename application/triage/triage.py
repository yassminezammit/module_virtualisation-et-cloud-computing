"""Service Triage d'EMIoT.

Consomme les mesures brutes (topic sensor_raw) et les republie
dans le topic de leur type : temperature ,humidity ou air_quality.
"""
import json
import os
import time

import pika

RABBITMQ_HOST = os.getenv("RABBITMQ_HOST", "localhost")
RABBITMQ_USER = os.getenv("RABBITMQ_USER", "guest")
RABBITMQ_PASSWORD = os.getenv("RABBITMQ_PASSWORD", "guest")
EXCHANGE = os.getenv("RABBITMQ_EXCHANGE", "emiot")
QUEUE = os.getenv("RABBITMQ_QUEUE", "triage")

TYPES = {"temperature", "humidity", "air_quality"}


def connecter():
    """Se connecte à RabbitMQ en réessayant tant qu'il n'est pas prêt."""
    credentials = pika.PlainCredentials(RABBITMQ_USER, RABBITMQ_PASSWORD)
    parametres = pika.ConnectionParameters(host=RABBITMQ_HOST, credentials=credentials, heartbeat=60)
    while True:
        try:
            return pika.BlockingConnection(parametres)
        except pika.exceptions.AMQPConnectionError:
            print("RabbitMQ indisponible, nouvel essai dans 5 s", flush=True)
            time.sleep(5)


def cle_de_routage(evenement):
    """Renvoie la clé <type>.<sensor_id>, ou None si le type est inconnu."""
    type_ = evenement.get("type")
    if type_ not in TYPES:
        return None
    return f"{type_}.{evenement.get('sensor_id', 'unknown')}"


def main():
    connexion = connecter()
    canal = connexion.channel()
    canal.exchange_declare(exchange=EXCHANGE, exchange_type="topic", durable=True)
    canal.queue_declare(queue=QUEUE, durable=True)
    canal.queue_bind(exchange=EXCHANGE, queue=QUEUE, routing_key="sensor_raw.*")
    canal.basic_qos(prefetch_count=10)

    def traiter(ch, methode, proprietes, corps):
        try:
            evenement = json.loads(corps)
        except json.JSONDecodeError:
            print("Message illisible ignoré", flush=True)
            ch.basic_ack(delivery_tag=methode.delivery_tag)
            return

        cle = cle_de_routage(evenement)
        if cle is None:
            print(f"Type inconnu ignoré : {evenement.get('type')}", flush=True)
        else:
            ch.basic_publish(
                exchange=EXCHANGE,
                routing_key=cle,
                body=json.dumps(evenement),
                properties=pika.BasicProperties(content_type="application/json", delivery_mode=2),
            )
            print(f"{methode.routing_key} -> {cle}", flush=True)
        ch.basic_ack(delivery_tag=methode.delivery_tag)

    canal.basic_consume(queue=QUEUE, on_message_callback=traiter)
    print("Triage en attente de messages sur sensor_raw.*", flush=True)
    canal.start_consuming()


if __name__ == "__main__":
    while True:
        try:
            main()
        except pika.exceptions.AMQPError as erreur:
            print(f"Connexion perdue ({erreur}), reconnexion", flush=True)
            time.sleep(5)
