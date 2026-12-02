from uuid import uuid4

from fastapi.testclient import TestClient

from app.main import app
from app.core.database import database
from app.services.intentos_service import intentos_service


client = TestClient(app)


def test_health():

    response = client.get("/api/health")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_ready_connected(monkeypatch):

    monkeypatch.setattr(
        database,
        "check_connection",
        lambda: True
    )

    response = client.get("/api/ready")

    assert response.status_code == 200
    assert response.json()["database"] == "connected"


def test_ready_disconnected(monkeypatch):

    monkeypatch.setattr(
        database,
        "check_connection",
        lambda: False
    )

    response = client.get("/api/ready")

    assert response.status_code == 503


def test_ultimos(monkeypatch):

    monkeypatch.setattr(
        intentos_service,
        "ultimos",
        lambda: []
    )

    response = client.get("/api/intentos/ultimos")

    assert response.status_code == 200
    assert response.json() == []


def test_dashboard_no_encontrado(monkeypatch):

    monkeypatch.setattr(
        intentos_service,
        "dashboard",
        lambda intento: {
            "resumen": None,
            "contenedores": []
        }
    )

    response = client.get(
        "/api/intentos/99999/dashboard"
    )

    assert response.status_code == 404


def test_evento_sin_token():

    response = client.post(
        "/api/intentos/11/eventos",
        json={
            "codigo": "ESF-01",
            "id_contenedor": 1,
            "clave_evento": str(uuid4())
        }
    )

    assert response.status_code == 401


def test_codigo_invalido():

    response = client.post(
        "/api/intentos/11/eventos",
        headers={
            "Authorization": "Bearer " + "a" * 64
        },
        json={
            "codigo": "OBJ-99",
            "id_contenedor": 1,
            "clave_evento": str(uuid4())
        }
    )

    assert response.status_code == 422


def test_contenedor_invalido():

    response = client.post(
        "/api/intentos/11/eventos",
        headers={
            "Authorization": "Bearer " + "a" * 64
        },
        json={
            "codigo": "ESF-01",
            "id_contenedor": 99,
            "clave_evento": str(uuid4())
        }
    )

    assert response.status_code == 422


def test_cache_control():

    response = client.get("/api/health")

    assert response.headers["Cache-Control"] == "no-store"


def test_websocket_snapshot(monkeypatch):

    monkeypatch.setattr(
        intentos_service,
        "ultimos",
        lambda: []
    )

    with client.websocket_connect(
        "/ws/monitor",
        headers={
            "Origin": "https://miltonja12.github.io"
        }
    ) as websocket:

        data = websocket.receive_json()

        assert data["evento"] == "snapshot"
        assert data["secuencia"] == 1
        assert data["ultimos_intentos"] == []