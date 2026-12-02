import asyncio

from fastapi import WebSocket


class WebSocketManager:

    def __init__(self):
        self.connections = {}

    async def connect(self, websocket: WebSocket):
        await websocket.accept()
        self.connections[websocket] = 0

    def disconnect(self, websocket: WebSocket):
        self.connections.pop(websocket, None)

    async def send(self, websocket, message):

        if websocket not in self.connections:
            return

        self.connections[websocket] += 1

        payload = {
            **message,
            "secuencia": self.connections[websocket]
        }

        try:
            await asyncio.wait_for(
                websocket.send_json(payload),
                timeout=5
            )

        except Exception:
            self.disconnect(websocket)

            try:
                await websocket.close()
            except Exception:
                pass

    async def broadcast(self, message):

        connections = list(self.connections)

        await asyncio.gather(
            *[
                self.send(websocket, message)
                for websocket in connections
            ]
        )


manager = WebSocketManager()

mutation_lock = asyncio.Lock()