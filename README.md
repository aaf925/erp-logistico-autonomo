# ERP Logístico Autónomo — Proyecto Final ITSI

Sistema distribuido y orientado a eventos para la gestión integral de un ERP logístico y de ventas. La plataforma se orquesta con **n8n**, persiste datos relacionales y vectoriales en **PostgreSQL 16 + pgvector**, desacopla operaciones mediante **RabbitMQ** y utiliza microservicios en **Python** para la API y el procesamiento asíncrono.

La IA es híbrida: permite un proveedor externo mediante API o ejecución local con **Ollama**, usando `nomic-embed-text` para embeddings y `hermes3` como LLM local.

> **Estado actual:** base técnica operativa. Los 13 workflows de n8n se incorporan de forma incremental en `workflows/` según el reparto del equipo. Este repositorio todavía no incluye sus archivos JSON.

---

## Arquitectura

```text
                         +---------------------------+
   Webhooks / Chat ----> |  n8n :5678                |
                         |  workflows + RAG + IA     |
                         +------+-------------+------+
                                |             |
                         HTTP   |             | AMQP
                                v             v
                         +------+------+  +---+-----------+
                         | API :8000   |  | RabbitMQ      |
                         | FastAPI     |  | :5672/:15672  |
                         +------+------+  +---+-----------+
                                |             |
                                |        +----+------------+
                                |        | Worker          |
                                |        | eventos + DLQ   |
                                |        +----+------------+
                                |             |
                                +------+------+
                                       v
                            +----------+-----------+
                            | PostgreSQL 16        |
                            | relacional + pgvector|
                            +----------------------+

   Perfiles opcionales: ai = Ollama | docs = Gotenberg + MinIO | security = Redis
```

### Stack

| Componente | Tecnología | Función |
|---|---|---|
| Orquestación | n8n | Workflows, sub-workflow de IA y gestión de errores |
| Persistencia | PostgreSQL 16 + pgvector | Datos relacionales, embeddings y RAG |
| Mensajería | RabbitMQ 3 | Colas duraderas, eventos y DLQ |
| API | FastAPI + Uvicorn | Endpoints HTTP |
| Worker | Python + pika | Consumo asíncrono de eventos |
| IA local | Ollama | `nomic-embed-text` y `hermes3` |
| Documentos | Gotenberg + MinIO | PDF, albaranes, facturas y archivado S3 |
| Seguridad | Redis | Rate limiting, antifraude y caché |

---

## Equipo y reparto de workflows

Cada integrante trabaja en sus propios archivos `.json` dentro de `workflows/` para evitar conflictos. Se priorizan los workflows principales `#1` a `#7`; después se abordan los extras `#8` a `#13`.

| Integrante | Bloque | Workflows principales | Workflows extras | Rama Git | Perfil |
|---|---|---|---|---|---|
| **Jorge González Muñoz** | Entrada de datos y seguridad | `#1` WF-01: Ingesta inicial y precios dinámicos | `#8` WF-08: Antifraude (`Redis` + `Crypto`) | `feat/jorge-ingesta-seguridad` | `security` |
| **Paola García Cárdenas** | Ciclo documental, reportes y cloud | `#2` WF-02: Compras y facturación PDF<br>`#5` WF-05: Reporte ejecutivo diario | `#9` WF-09: Archivado MinIO + `.zip` | `feat/paola-documental-cloud` | `docs` |
| **Antonio Rafael Nieto Mora** | Operaciones, almacén y proveedores | `#3` WF-03: Reaprovisionamiento interactivo (Telegram) | `#10` WF-10: Albaranes foto/PDF<br>`#11` WF-11: Correos de proveedores (IMAP) | `feat/nieto-operaciones-almacen` | Base |
| **Ana María Ortiz Campoy** | Resiliencia e incidencias | `#7` WF-ERR: Gestión de errores y rescate de DLQ | `#12` WF-12: Escalado GitHub/Trello + `Compare Datasets` | `feat/ana-resiliencia-dlq` | Base |
| **Alejandro Avilés Fernández** | IA local, RAG y chat | `#4` WF-04: Devoluciones y reseñas con RAG<br>`#6` WF-06: Motor IA híbrido | `#13` WF-13: Asistente interno (`Chat Trigger` + `AI Agent`) | `feat/alejandro-ia-rag` | `ai` |

### Convenciones de trabajo

- Un archivo JSON por workflow, exportado desde n8n y versionado en `workflows/`.
- Nombres recomendados: `wf-01-ingesta-precios.json`, `wf-02-compras-facturacion.json`, `wf-err-gestion-errores.json`.
- No incluir credenciales reales en los JSON: usar credenciales de n8n o variables de entorno.
- Cada rama se integra mediante pull request con revisión de al menos otra persona.
- El sub-workflow de IA (`WF-06`) debe mantenerse reutilizable por el resto de flujos.
- Los errores deben publicarse en la cola principal y, tras el número de reintentos acordado, terminar en la DLQ para su rescate.

### Contrato de salida de WF-06

El motor de IA híbrido devuelve un JSON normalizado. El campo `sentimiento` debe usar exactamente los valores admitidos por PostgreSQL: `positivo`, `neutral` o `negativo`.

```json
{
  "intencion": "devolucion",
  "sentimiento": "neutral",
  "urgencia": "media",
  "respuesta": "Texto de respuesta generado",
  "confianza": 0.0
}
```

El valor debe ser siempre `neutral` para coincidir con el CHECK de `db/init.sql`.

### Estado de implementación

| Workflow | Estado | Responsable |
|---|---|---|
| `#1` WF-01 | Pendiente | Jorge |
| `#2` WF-02 | Pendiente | Paola |
| `#3` WF-03 | Pendiente | Antonio |
| `#4` WF-04 | Pendiente | Alejandro |
| `#5` WF-05 | Pendiente | Paola |
| `#6` WF-06 | Pendiente | Alejandro |
| `#7` WF-ERR | Pendiente | Ana |
| `#8` WF-08 | Pendiente | Jorge |
| `#9` WF-09 | Pendiente | Paola |
| `#10` WF-10 | Pendiente | Antonio |
| `#11` WF-11 | Pendiente | Antonio |
| `#12` WF-12 | Pendiente | Ana |
| `#13` WF-13 | Pendiente | Alejandro |

---

## Arranque rápido

### 1. Clonar y preparar el entorno

```bash
git clone <URL_DEL_REPO>
cd erp-logistico-autonomo
cp .env.example .env
```

En PowerShell:

```powershell
Copy-Item .env.example .env
```

Edita `.env` y sustituye todas las contraseñas y claves de ejemplo. No subas `.env` al repositorio.

### 2. Levantar los servicios base

```bash
docker compose up -d --build
docker compose ps
```

### 3. Comprobar la plataforma

```bash
curl http://localhost:8000/health
docker compose logs -f api worker
```

| Servicio | URL local |
|---|---|
| n8n | http://localhost:5678 |
| API y Swagger | http://localhost:8000/docs |
| RabbitMQ Management | http://localhost:15672 |
| PostgreSQL | `localhost:5432` |
| MinIO Console (perfil `docs`) | http://localhost:9001 |
| Gotenberg (perfil `docs`) | http://localhost:3000 |
| Ollama (perfil `ai`) | http://localhost:11434 |

Todos los puertos están publicados exclusivamente en `127.0.0.1`. La red `erp_net` es una red bridge privada del proyecto.

### 4. Activar perfiles opcionales

```bash
# IA local
docker compose --profile ai up -d

# Documentos y almacenamiento
docker compose --profile docs up -d

# Seguridad
docker compose --profile security up -d

# Combinar perfiles
docker compose --profile ai --profile docs --profile security up -d
```

### 5. Preparar modelos locales

```bash
docker compose --profile ai exec ollama ollama pull nomic-embed-text
docker compose --profile ai exec ollama ollama pull hermes3
```

Para usar IA local, cambia en `.env`:

```dotenv
AI_PROVIDER=ollama
OLLAMA_BASE_URL=http://ollama:11434
OLLAMA_LLM_MODEL=hermes3
OLLAMA_EMBEDDING_MODEL=nomic-embed-text
```

Para usar un proveedor externo:

```dotenv
AI_PROVIDER=api
AI_API_KEY=tu_clave
AI_MODEL=gpt-4o-mini
```

Los embeddings del RAG se almacenan con dimensión **768**, compatible con `nomic-embed-text`. Si se cambia el modelo de embeddings, hay que ajustar la dimensión de `documentos_conocimiento.embedding`.

### 6. Importar workflows

Los workflows se importan desde la interfaz de n8n o mediante su API. Los JSON exportados deben guardarse en `workflows/` y commitearse en la rama correspondiente. El orden recomendado es `#1` a `#7` y después `#8` a `#13`.

---

## RabbitMQ y DLQ

La infraestructura base declara el siguiente topología desde el worker:

- Cola principal durable: `erp.eventos`.
- Exchange de mensajes muertos: `erp.dlx` (direct).
- Cola de mensajes muertos durable: `erp.eventos.dlq`.
- La cola principal usa `x-dead-letter-exchange=erp.dlx` y `x-dead-letter-routing-key=erp.eventos`.

Cuando el worker rechaza un mensaje con `requeue=False`, RabbitMQ lo redirige automáticamente a la DLQ. El workflow `WF-ERR` será el encargado de inspeccionar, clasificar y reprocesar esos mensajes.

Las variables implicadas son:

```dotenv
RABBITMQ_QUEUE=erp.eventos
RABBITMQ_DLX=erp.dlx
RABBITMQ_DLQ=erp.eventos.dlq
```

Si ya existía la cola `erp.eventos` sin estos argumentos, hay que eliminarla o recrear el volumen de RabbitMQ para evitar un conflicto de declaración:

```bash
docker compose down
docker volume rm erp-logistico-autonomo_rabbitmq_data
docker compose up -d
```

---

## PostgreSQL y RAG

`db/init.sql` se ejecuta automáticamente la primera vez que se crea el volumen de PostgreSQL. Incluye la extensión `vector`, las tablas del dominio, índices y la tabla de conocimiento para RAG:

| Tabla | Uso |
|---|---|
| `clientes` | Clientes y datos de contacto |
| `productos` | Catálogo, precio, stock y stock mínimo |
| `ventas` | Ventas, estado e importe |
| `devoluciones` | Solicitudes, sentimiento, urgencia y resolución |
| `resenas` | Reseñas, sentimiento y motivo clasificado |
| `ordenes_reposicion` | Reposición de stock y proveedores |
| `log_errores` | Errores de workflows con payload JSONB |
| `documentos_conocimiento` | Fragmentos de documentación y embeddings vectoriales |

La tabla `documentos_conocimiento` almacena `embedding vector(768)` y tiene un índice HNSW con distancia coseno para búsquedas semánticas. El documento `docs/politica_devoluciones.md` está preparado para incorporarse al RAG.

Si el volumen ya existe, `init.sql` no se vuelve a ejecutar. Para aplicar los cambios en desarrollo:

```bash
docker compose down -v
docker compose up -d --build
```

Advertencia: `down -v` elimina PostgreSQL, RabbitMQ, n8n y el resto de volúmenes persistidos.

---

## Variables de entorno

La plantilla completa está en `.env.example`.

| Sección | Variables principales |
|---|---|
| PostgreSQL | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `POSTGRES_PORT` |
| RabbitMQ | `RABBITMQ_USER`, `RABBITMQ_PASSWORD`, `RABBITMQ_QUEUE`, `RABBITMQ_DLX`, `RABBITMQ_DLQ` |
| n8n | `N8N_HOST`, `N8N_PORT`, `N8N_WEBHOOK_URL`, `N8N_ENCRYPTION_KEY`, `N8N_SECURE_COOKIE`, `GENERIC_TIMEZONE` |
| IA híbrida | `AI_PROVIDER`, `AI_API_KEY`, `AI_MODEL`, `OLLAMA_BASE_URL`, `OLLAMA_LLM_MODEL`, `OLLAMA_EMBEDDING_MODEL` |
| API | `API_PORT`, `LOG_LEVEL` |
| Documentos | `GOTENBERG_URL`, `MINIO_ENDPOINT`, `MINIO_ROOT_USER`, `MINIO_ROOT_PASSWORD`, `MINIO_BUCKET` |
| Seguridad | `REDIS_HOST`, `REDIS_PASSWORD`, `REDIS_PORT`, `JWT_SECRET`, `HMAC_SECRET` |
| Integraciones | `TELEGRAM_*`, `GITHUB_*`, `TRELLO_*`, `IMAP_*`, `SMTP_*` |

Las integraciones pueden configurarse también como credenciales dentro de n8n. Las variables de entorno están disponibles para los flujos que las necesiten.

## Configuración rápida del `.env`

Tras ejecutar `cp .env.example .env`, el entorno base arranca sin modificar nada. Para desarrollo local solo conviene cambiar `POSTGRES_PASSWORD`, `RABBITMQ_PASSWORD` y `N8N_ENCRYPTION_KEY`.

Cada integrante debe rellenar sus variables concretas únicamente cuando empiece sus workflows:

| Integrante | Variables |
|---|---|
| Jorge | `REDIS_PASSWORD`, `HMAC_SECRET` |
| Paola | `MINIO_ROOT_PASSWORD`, `SMTP_*` |
| Nieto | `TELEGRAM_*`, `IMAP_*` |
| Ana | `TELEGRAM_*`, `GITHUB_*` o `TRELLO_*` |
| Alejandro | `AI_PROVIDER`, `AI_API_KEY` |

---

## Estructura del proyecto

```text
erp-logistico-autonomo/
├── .env.example
├── .gitignore
├── README.md
├── docker-compose.yml
├── api/
│   ├── Dockerfile
│   ├── main.py
│   └── requirements.txt
├── db/
│   └── init.sql
├── docs/
│   └── politica_devoluciones.md
├── tests/
│   └── .gitkeep
├── worker/
│   ├── Dockerfile
│   ├── requirements.txt
│   └── worker.py
└── workflows/
    └── .gitkeep
```

- `workflows/`: JSON exportados de n8n, un archivo independiente por workflow.
- `tests/`: pruebas unitarias y de integración.
- `docs/`: documentación funcional y fuentes del RAG.

---

## Operación y validación

```bash
# Validar la configuración de Compose
docker compose config -q

# Validar también los perfiles opcionales
docker compose --profile ai --profile docs --profile security config -q

# Ver estado y salud
docker compose ps
docker compose logs -f n8n api worker

# Detener sin borrar datos
docker compose down

# Detener y borrar volúmenes
docker compose down -v
```

El endpoint de salud de la API responde:

```json
{"status":"ok","service":"api","timestamp":"..."}
```

El worker actualiza `/tmp/worker_healthy` mientras está conectado; ese archivo alimenta su healthcheck.

---

## Seguridad

- Los puertos administrativos solo se publican en `127.0.0.1`.
- No versionar `.env`, credenciales de n8n, tokens de Telegram, GitHub, Trello ni contraseñas IMAP/SMTP.
- Usar claves aleatorias de al menos 32 caracteres para `N8N_ENCRYPTION_KEY` y `JWT_SECRET`.
- Mantener los workflows exportados sin secretos embebidos.
- Revisar los permisos de la cuenta de PostgreSQL antes de exponer la plataforma fuera del entorno local.

---

## Próximos hitos

1. Completar y probar los workflows principales `#1` a `#7`.
2. Implementar los extras `#8` a `#13` y la gestión de incidencias con DLQ.
3. Incorporar la política de devoluciones al RAG y validar búsquedas semánticas.
4. Añadir pruebas de integración para API, worker, colas y esquema.
5. Preparar la demostración final con datos de ejemplo y guion de defensa.
