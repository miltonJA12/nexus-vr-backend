from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.core.database import database


router = APIRouter(
    prefix="/api",
    tags=["Health"]
)


@router.get("/health")
def health():

    return {
        "status": "ok"
    }


@router.get("/ready")
def ready():

    try:

        if database.check_connection():

            return {
                "status": "ok",
                "database": "connected"
            }

    except Exception:

        pass

    return JSONResponse(
        status_code=503,
        content={
            "status": "unavailable",
            "database": "disconnected"
        }
    )