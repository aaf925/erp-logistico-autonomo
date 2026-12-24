from copy import deepcopy
from datetime import datetime, timezone
from typing import Any

from fastapi import FastAPI, HTTPException, Query

app = FastAPI(
    title="ERP Logístico Autónomo API",
    version="0.1.0",
    description="API base del ERP logístico orientado a eventos.",
)

DEFAULT_CATALOGO: list[dict[str, Any]] = [
    {
        "external_id": "SKU-001",
        "nombre": "Palet Europeo EPAL 120x80",
        "categoria": "Embalaje",
        "precio": 18.50,
        "stock": 45,
        "stock_minimo": 10,
    },
    {
        "external_id": "SKU-002",
        "nombre": "Caja Cartón Doble Canal 60x40x40",
        "categoria": "Embalaje",
        "precio": 2.40,
        "stock": 320,
        "stock_minimo": 50,
    },
    {
        "external_id": "SKU-003",
        "nombre": "Film Estirable Transparente 23 micras",
        "categoria": "Consumibles",
        "precio": 9.95,
        "stock": 80,
        "stock_minimo": 20,
    },
    {
        "external_id": "SKU-004",
        "nombre": "Transpaleta Manual 2500 kg",
        "categoria": "Maquinaria",
        "precio": 349.00,
        "stock": 6,
        "stock_minimo": 2,
    },
    {
        "external_id": "SKU-005",
        "nombre": "Escáner Código de Barras Inalámbrico 2D",
        "categoria": "Tecnología",
        "precio": 79.90,
        "stock": 14,
        "stock_minimo": 5,
    },
]

_catalogo_actual: list[dict[str, Any]] = deepcopy(DEFAULT_CATALOGO)
_catalogo_disponible: bool = True


@app.get("/health", tags=["sistema"])
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": "api",
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }


@app.get("/catalogo", tags=["catalogo"])
def obtener_catalogo(
    escenario: str | None = Query(
        default=None,
        description="Escenario opcional de prueba: vacio, error.",
    ),
) -> list[dict[str, Any]]:
    if not _catalogo_disponible or escenario == "error":
        raise HTTPException(
            status_code=503,
            detail="Fuente de catálogo temporalmente no disponible",
        )
    if escenario == "vacio":
        return []
    return _catalogo_actual


@app.put("/catalogo", tags=["catalogo"])
def actualizar_catalogo(productos: list[dict[str, Any]]) -> dict[str, Any]:
    global _catalogo_actual
    _catalogo_actual = deepcopy(productos)
    return {
        "status": "ok",
        "total": len(_catalogo_actual),
    }


@app.post("/catalogo/estado", tags=["catalogo"])
def cambiar_estado_catalogo(
    disponible: bool = Query(
        ...,
        description="Indica si la fuente de catálogo responde o simula indisponibilidad (HTTP 503).",
    ),
) -> dict[str, Any]:
    global _catalogo_disponible
    _catalogo_disponible = disponible
    return {
        "status": "ok",
        "disponible": _catalogo_disponible,
    }


@app.post("/catalogo/reset", tags=["catalogo"])
def resetear_catalogo() -> dict[str, Any]:
    global _catalogo_actual, _catalogo_disponible
    _catalogo_actual = deepcopy(DEFAULT_CATALOGO)
    _catalogo_disponible = True
    return {
        "status": "ok",
        "disponible": _catalogo_disponible,
        "total": len(_catalogo_actual),
    }
