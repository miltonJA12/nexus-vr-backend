import logging

from datetime import datetime, timezone
from decimal import Decimal
from time import monotonic

from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Path
)

from fastapi.security import (
    HTTPBearer,
    HTTPAuthorizationCredentials
)

from starlette.concurrency import run_in_threadpool

from mysql.connector import Error

from app.schemas.intentos import (
    IntentoCreado,
    ClasificacionRequest
)

from app.services.intentos_service import (
    intentos_service
)

from app.websockets.manager import (
    manager,
    mutation_lock
)


router = APIRouter(
    prefix="/api/intentos",
    tags=["Intentos VR"]
)

security = HTTPBearer(auto_error=False)

logger = logging.getLogger(__name__)

last_creation = 0.0


def serialize(value):

    if isinstance(value, Decimal):
        return float(value)

    if isinstance(value, datetime):

        if value.tzinfo is None:
            value = value.replace(tzinfo=timezone.utc)

        return value.astimezone(
            timezone.utc
        ).isoformat().replace("+00:00", "Z")

    if isinstance(value, list):
        return [serialize(item) for item in value]

    if isinstance(value, dict):

        return {
            key: serialize(item)
            for key, item in value.items()
        }

    return value


def get_token(
    credentials: HTTPAuthorizationCredentials = Depends(security)
):

    if credentials is None:

        raise HTTPException(
            status_code=401,
            detail="Token requerido",
            headers={"WWW-Authenticate": "Bearer"}
        )

    token = credentials.credentials

    if len(token) != 64 or any(
        char not in "0123456789abcdefABCDEF"
        for char in token
    ):

        raise HTTPException(
            status_code=401,
            detail="Token inválido"
        )

    return token


async def execute(function, *args):

    try:

        result = await run_in_threadpool(
            function,
            *args
        )

        return serialize(result)

    except Error as error:

        if error.errno == 1644:

            message = error.msg or ""

            if "token" in message.lower():

                raise HTTPException(
                    status_code=403,
                    detail="Intento o token inválido"
                ) from error

            if message in (
                "UUID inválido",
                "Objeto o contenedor inválido"
            ):

                raise HTTPException(
                    status_code=422,
                    detail=message
                ) from error

            raise HTTPException(
                status_code=409,
                detail=message
            ) from error

        logger.warning(
            "Error MySQL: código %s",
            error.errno
        )

        raise HTTPException(
            status_code=503,
            detail="Base de datos no disponible"
        ) from error

    except RuntimeError as error:

        raise HTTPException(
            status_code=503,
            detail="Base de datos no disponible"
        ) from error


def build_snapshot():

    ultimos = intentos_service.ultimos()

    if not ultimos:

        return {
            "resumen": None,
            "contenedores": [],
            "ultimos_intentos": [],
            "historico": []
        }

    latest_id = ultimos[0]["id_intento"]

    dashboard = intentos_service.dashboard(
        latest_id
    )

    historico = intentos_service.historico(
        latest_id
    )

    return {
        "resumen": dashboard["resumen"],
        "contenedores": dashboard["contenedores"],
        "ultimos_intentos": ultimos,
        "historico": historico
    }


async def notify(evento, id_intento):

    try:

        snapshot = await execute(build_snapshot)

        await manager.broadcast({
            "evento": evento,
            "id_intento_modificado": id_intento,
            **snapshot
        })

    except Exception:

        logger.warning(
            "No se pudo emitir actualización WSS"
        )


@router.post(
    "",
    status_code=201,
    response_model=IntentoCreado
)
async def iniciar():

    global last_creation

    async with mutation_lock:

        if monotonic() - last_creation < 1:

            raise HTTPException(
                status_code=429,
                detail="Demasiadas solicitudes"
            )

        result = await execute(
            intentos_service.iniciar
        )

        last_creation = monotonic()

        await notify(
            "intento_iniciado",
            result["id_intento"]
        )

        return result


@router.get("/ultimos")
async def ultimos():

    return await execute(
        intentos_service.ultimos
    )


@router.get("/{id_intento}/dashboard")
async def dashboard(
    id_intento: int = Path(gt=0)
):

    result = await execute(
        intentos_service.dashboard,
        id_intento
    )

    if result["resumen"] is None:

        raise HTTPException(
            status_code=404,
            detail="Intento no encontrado"
        )

    return result


@router.get("/{id_intento}/eventos")
async def historico(
    id_intento: int = Path(gt=0)
):

    result = await execute(
        intentos_service.dashboard,
        id_intento
    )

    if result["resumen"] is None:

        raise HTTPException(
            status_code=404,
            detail="Intento no encontrado"
        )

    return await execute(
        intentos_service.historico,
        id_intento
    )


@router.post("/{id_intento}/eventos")
async def registrar(
    body: ClasificacionRequest,
    id_intento: int = Path(gt=0),
    token: str = Depends(get_token)
):

    async with mutation_lock:

        result = await execute(
            intentos_service.registrar,
            id_intento,
            token,
            body.codigo,
            body.id_contenedor,
            body.clave_evento
        )

        await notify(
            "clasificacion_registrada",
            id_intento
        )

        return result


@router.put("/{id_intento}/finalizar")
async def finalizar(
    id_intento: int = Path(gt=0),
    token: str = Depends(get_token)
):

    async with mutation_lock:

        result = await execute(
            intentos_service.finalizar,
            id_intento,
            token
        )

        await notify(
            "intento_finalizado",
            id_intento
        )

        return result


@router.put("/{id_intento}/cancelar")
async def cancelar(
    id_intento: int = Path(gt=0),
    token: str = Depends(get_token)
):

    async with mutation_lock:

        result = await execute(
            intentos_service.cancelar,
            id_intento,
            token
        )

        await notify(
            "intento_cancelado",
            id_intento
        )

        return result