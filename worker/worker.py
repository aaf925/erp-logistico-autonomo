from __future__ import annotations

import logging
import os
import signal
import time
from pathlib import Path

import pika

logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
LOGGER = logging.getLogger("erp-worker")

QUEUE = os.getenv("RABBITMQ_QUEUE", "erp.eventos")
DLX = os.getenv("RABBITMQ_DLX", "erp.dlx")
DLQ = os.getenv("RABBITMQ_DLQ", "erp.eventos.dlq")
HEARTBEAT_FILE = Path(os.getenv("WORKER_HEARTBEAT_FILE", "/tmp/worker_healthy"))
_running = True


def _handle_shutdown(signum: int, _frame: object) -> None:
    global _running
    LOGGER.info("Señal %s recibida; cerrando worker", signum)
    _running = False


def _connection_parameters() -> pika.ConnectionParameters:
    credentials = pika.PlainCredentials(
        os.getenv("RABBITMQ_USER", "erp"),
        os.getenv("RABBITMQ_PASSWORD", "erp"),
    )
    return pika.ConnectionParameters(
        host=os.getenv("RABBITMQ_HOST", "rabbitmq"),
        port=int(os.getenv("RABBITMQ_PORT", "5672")),
        virtual_host=os.getenv("RABBITMQ_VHOST", "/"),
        credentials=credentials,
        heartbeat=30,
        blocked_connection_timeout=30,
    )


def _on_message(
    channel: pika.adapters.blocking_connection.BlockingChannel,
    method: pika.spec.Basic.Deliver,
    _properties: pika.spec.BasicProperties,
    body: bytes,
) -> None:
    try:
        message = body.decode("utf-8", errors="replace")
        LOGGER.info("Evento recibido delivery_tag=%s body=%s", method.delivery_tag, message)
        channel.basic_ack(delivery_tag=method.delivery_tag)
    except Exception:
        LOGGER.exception("Error procesando evento delivery_tag=%s", method.delivery_tag)
        channel.basic_nack(delivery_tag=method.delivery_tag, requeue=False)


def main() -> None:
    signal.signal(signal.SIGINT, _handle_shutdown)
    signal.signal(signal.SIGTERM, _handle_shutdown)

    while _running:
        connection = None
        try:
            connection = pika.BlockingConnection(_connection_parameters())
            channel = connection.channel()
            channel.exchange_declare(exchange=DLX, exchange_type="direct", durable=True)
            channel.queue_declare(queue=DLQ, durable=True)
            channel.queue_bind(queue=DLQ, exchange=DLX, routing_key=QUEUE)
            channel.queue_declare(
                queue=QUEUE,
                durable=True,
                arguments={
                    "x-dead-letter-exchange": DLX,
                    "x-dead-letter-routing-key": QUEUE,
                },
            )
            channel.basic_qos(prefetch_count=1)
            channel.basic_consume(queue=QUEUE, on_message_callback=_on_message)

            HEARTBEAT_FILE.touch()
            LOGGER.info("Worker conectado a RabbitMQ; cola=%s dlq=%s", QUEUE, DLQ)

            while _running and connection.is_open:
                connection.process_data_events(time_limit=1)
                HEARTBEAT_FILE.touch()
        except (pika.exceptions.AMQPError, OSError):
            LOGGER.exception("Conexión con RabbitMQ perdida; reintentando en 5 segundos")
            if _running:
                time.sleep(5)
        finally:
            if connection is not None and connection.is_open:
                connection.close()

    LOGGER.info("Worker detenido")


if __name__ == "__main__":
    main()
