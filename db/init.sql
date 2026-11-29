CREATE SCHEMA IF NOT EXISTS n8n;

CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS clientes (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre VARCHAR(160) NOT NULL,
    email VARCHAR(320) NOT NULL UNIQUE,
    direccion TEXT,
    ciudad VARCHAR(120),
    fecha_registro TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS productos (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    external_id VARCHAR(100) NOT NULL UNIQUE,
    nombre VARCHAR(200) NOT NULL,
    categoria VARCHAR(120) NOT NULL,
    precio NUMERIC(12, 2) NOT NULL CHECK (precio >= 0),
    stock INTEGER NOT NULL DEFAULT 0 CHECK (stock >= 0),
    stock_minimo INTEGER NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
    ultima_actualizacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ventas (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id BIGINT NOT NULL REFERENCES clientes (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    producto_id BIGINT NOT NULL REFERENCES productos (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    cantidad INTEGER NOT NULL CHECK (cantidad > 0),
    total NUMERIC(12, 2) NOT NULL CHECK (total >= 0),
    estado VARCHAR(30) NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'pagada', 'en_revision', 'enviada', 'entregada', 'cancelada', 'devuelta')),
    fecha_venta TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS devoluciones (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    venta_id BIGINT NOT NULL REFERENCES ventas (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    motivo TEXT NOT NULL,
    sentimiento VARCHAR(20) NOT NULL DEFAULT 'neutral'
        CHECK (sentimiento IN ('positivo', 'neutral', 'negativo')),
    urgencia VARCHAR(20) NOT NULL DEFAULT 'media'
        CHECK (urgencia IN ('baja', 'media', 'alta', 'critica')),
    estado VARCHAR(30) NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'en_revision', 'aprobada', 'rechazada', 'reembolsada', 'completada')),
    resolucion TEXT,
    fecha_solicitud TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS resenas (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id BIGINT NOT NULL REFERENCES clientes (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    producto_id BIGINT NOT NULL REFERENCES productos (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    comentario TEXT NOT NULL,
    sentimiento VARCHAR(20) NOT NULL DEFAULT 'neutral'
        CHECK (sentimiento IN ('positivo', 'neutral', 'negativo')),
    motivo_clasificado VARCHAR(120),
    fecha_resena TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ordenes_reposicion (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    producto_id BIGINT NOT NULL REFERENCES productos (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    cantidad INTEGER NOT NULL CHECK (cantidad > 0),
    estado VARCHAR(30) NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'aprobada', 'en_transito', 'recibida', 'cancelada')),
    fecha_creacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_recepcion TIMESTAMPTZ,
    CHECK (fecha_recepcion IS NULL OR fecha_recepcion >= fecha_creacion)
);

CREATE TABLE IF NOT EXISTS log_errores (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    workflow_nombre VARCHAR(150) NOT NULL,
    origen VARCHAR(150) NOT NULL,
    detalle_error TEXT NOT NULL,
    payload_json JSONB NOT NULL DEFAULT '{}'::JSONB,
    resuelto BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_error TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_clientes_ciudad ON clientes (ciudad);
CREATE INDEX IF NOT EXISTS idx_productos_categoria ON productos (categoria);
CREATE INDEX IF NOT EXISTS idx_productos_stock ON productos (stock);
CREATE INDEX IF NOT EXISTS idx_ventas_cliente_id ON ventas (cliente_id);
CREATE INDEX IF NOT EXISTS idx_ventas_producto_id ON ventas (producto_id);
CREATE INDEX IF NOT EXISTS idx_ventas_fecha_venta ON ventas (fecha_venta DESC);
CREATE INDEX IF NOT EXISTS idx_devoluciones_venta_id ON devoluciones (venta_id);
CREATE INDEX IF NOT EXISTS idx_devoluciones_estado ON devoluciones (estado);
CREATE INDEX IF NOT EXISTS idx_devoluciones_fecha_solicitud ON devoluciones (fecha_solicitud DESC);
CREATE INDEX IF NOT EXISTS idx_resenas_cliente_id ON resenas (cliente_id);
CREATE INDEX IF NOT EXISTS idx_resenas_producto_id ON resenas (producto_id);
CREATE INDEX IF NOT EXISTS idx_resenas_motivo_clasificado ON resenas (motivo_clasificado);
CREATE INDEX IF NOT EXISTS idx_ordenes_reposicion_producto_id ON ordenes_reposicion (producto_id);
CREATE INDEX IF NOT EXISTS idx_ordenes_reposicion_estado ON ordenes_reposicion (estado);
CREATE INDEX IF NOT EXISTS idx_log_errores_workflow ON log_errores (workflow_nombre);
CREATE INDEX IF NOT EXISTS idx_log_errores_fecha ON log_errores (fecha_error DESC);
CREATE INDEX IF NOT EXISTS idx_log_errores_payload ON log_errores USING GIN (payload_json);
CREATE INDEX IF NOT EXISTS idx_log_errores_pendientes ON log_errores (fecha_error DESC) WHERE resuelto = FALSE;

CREATE TABLE IF NOT EXISTS documentos_conocimiento (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fuente VARCHAR(255) NOT NULL,
    titulo VARCHAR(255) NOT NULL,
    contenido TEXT NOT NULL,
    embedding vector(768),
    metadatos JSONB NOT NULL DEFAULT '{}'::JSONB,
    fecha_creacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_actualizacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_documentos_conocimiento_fuente ON documentos_conocimiento (fuente);
CREATE INDEX IF NOT EXISTS idx_documentos_conocimiento_metadatos ON documentos_conocimiento USING GIN (metadatos);
CREATE INDEX IF NOT EXISTS idx_documentos_conocimiento_embedding
    ON documentos_conocimiento USING hnsw (embedding vector_cosine_ops);
