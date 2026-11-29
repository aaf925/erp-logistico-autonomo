from datetime import datetime, timezone

from fastapi import FastAPI

app = FastAPI(
    title="ERP Logístico Autónomo API",
    version="0.1.0",
    description="API base del ERP logístico orientado a eventos.",
)


@app.get("/health", tags=["sistema"])
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": "api",
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
