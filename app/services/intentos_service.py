import hashlib
import secrets

from app.repositories.intentos_repository import (
    intentos_repository
)


class IntentosService:

    def __init__(self):

        self.repository = intentos_repository

    def iniciar(self):

        token = secrets.token_hex(32)

        token_hash = hashlib.sha256(
            token.encode("utf-8")
        ).hexdigest()

        id_intento = self.repository.iniciar(
            token_hash
        )

        return {
            "id_intento": id_intento,
            "token": token
        }

    def ultimos(self):

        return self.repository.ultimos()

    def dashboard(self, id_intento):

        return self.repository.dashboard(
            id_intento
        )

    def historico(self, id_intento):

        return self.repository.historico(
            id_intento
        )

    def registrar(
        self,
        id_intento,
        token,
        codigo,
        id_contenedor,
        clave_evento
    ):

        return self.repository.registrar(
            id_intento,
            token,
            codigo,
            id_contenedor,
            str(clave_evento)
        )

    def finalizar(self, id_intento, token):

        return self.repository.finalizar(
            id_intento,
            token
        )

    def cancelar(self, id_intento, token):

        return self.repository.cancelar(
            id_intento,
            token
        )


intentos_service = IntentosService()