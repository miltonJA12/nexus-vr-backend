import asyncio

from datetime import datetime, timezone

from fastapi import (
    FastAPI,
    WebSocket,
    WebSocketDisconnect,
    Request
)

from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings

from app.routers.health import (
    router as health_router
)

from app.routers.intentos import (
    router as intentos_router,
    build_snapshot,
    execute
)

from app.websockets.manager import (
    manager,
    mutation_lock
)


app = FastAPI(
    title=settings.app_name,
    description=(
        "API REST y WebSockets para el "
        "monitoreo remoto de entornos "
        "virtuales en tiempo real."
    ),
    version="3.3.0",
    docs_url="/docs",
    redoc_url="/redoc"
)


app.add_middleware(
    CORSMiddleware,
    allow_origins=list(settings.allowed_origins),
    allow_credentials=False,
    allow_methods=[
        "GET",
        "POST",
        "PUT",
        "OPTIONS"
    ],
    allow_headers=[
        "Authorization",
        "Content-Type"
    ]
)


@app.middleware("http")
async def disable_cache(
    request: Request,
    call_next
):

    response = await call_next(request)

    if request.url.path.startswith("/api/"):

        response.headers[
            "Cache-Control"
        ] = "no-store"

    return response


app.include_router(health_router)

app.include_router(intentos_router)


@app.websocket("/ws/monitor")
async def websocket_monitor(websocket: WebSocket):

    origin = websocket.headers.get("origin")

    if (
        origin is not None
        and origin not in settings.allowed_origins
    ):

        await websocket.close(code=1008)
        return

    try:

        async with mutation_lock:

            await manager.connect(websocket)

            snapshot = await execute(
                build_snapshot
            )

            await manager.send(
                websocket,
                {
                    "evento": "snapshot",
                    **snapshot
                }
            )

        while websocket in manager.connections:

            try:

                await asyncio.wait_for(
                    websocket.receive_text(),
                    timeout=25
                )

            except asyncio.TimeoutError:

                async with mutation_lock:

                    await manager.send(
                        websocket,
                        {
                            "evento": "heartbeat",
                            "fecha_hora": datetime.now(
                                timezone.utc
                            ).isoformat()
                        }
                    )

    except WebSocketDisconnect:

        pass

    except Exception:

        try:

            await manager.send(
                websocket,
                {
                    "evento": "error",
                    "mensaje": "Servicio no disponible"
                }
            )

            await websocket.close(code=1011)

        except Exception:

            pass

    finally:

        manager.disconnect(websocket)