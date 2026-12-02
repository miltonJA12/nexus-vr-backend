
# NEXUS VR Backend

## Práctica 3.3 - Monitoreo remoto de entornos virtuales en tiempo real

**Alumno:** Milton Juarez Austria
**Institución:** Tecnológico Nacional de México, Campus Pachuca.

## Tecnologías

- Python 3.12
- FastAPI
- Uvicorn
- MySQL 8.4
- AWS EC2
- AWS RDS
- WebSockets
- Nginx
- Pytest

## Arquitectura

El backend administra los intentos y eventos de clasificación
del aula virtual mediante procedimientos almacenados en MySQL.
Las actualizaciones se transmiten al monitor remoto por WebSockets.

## Endpoints REST

| Método | Ruta                         |
| ------- | ---------------------------- |
| GET     | /api/health                  |
| GET     | /api/ready                   |
| POST    | /api/intentos                |
| GET     | /api/intentos/ultimos        |
| GET     | /api/intentos/{id}/dashboard |
| GET     | /api/intentos/{id}/eventos   |
| POST    | /api/intentos/{id}/eventos   |
| PUT     | /api/intentos/{id}/finalizar |
| PUT     | /api/intentos/{id}/cancelar  |

## WebSocket

- /ws/monitor

## Seguridad

- Conexiones MySQL mediante TLS.
- Usuario de aplicación con permisos EXECUTE.
- Autenticación Bearer por intento.
- Validación de datos mediante Pydantic.
- Idempotencia mediante UUID.
- CORS con orígenes autorizados.
- Credenciales mediante variables de entorno.

## Instalación

python -m venv .venv

pip install -r requirements.txt

Configurar el archivo .env a partir de .env.example.

## Ejecución

uvicorn app.main:app --host 127.0.0.1 --port 8000 --workers 1

## Pruebas

python -m pytest tests -v

Resultado local: 10 pruebas superadas.

## Estado

Backend desarrollado y probado localmente.
Despliegue e integración con AWS pendientes de validación.
