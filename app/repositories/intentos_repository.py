from app.core.database import database


class IntentosRepository:

    def _call(self, procedure, args=()):

        with database.connection() as connection:

            cursor = connection.cursor()

            try:
                output = cursor.callproc(procedure, args)

                result_sets = []

                for result in cursor.stored_results():

                    columns = result.column_names

                    rows = [
                        dict(zip(columns, row))
                        for row in result.fetchall()
                    ]

                    result_sets.append(rows)

                return output, result_sets

            finally:
                cursor.close()

    def iniciar(self, token_hash):

        output, _ = self._call(
            "sp_iniciar_intento",
            (token_hash, 0)
        )

        return int(output[1])

    def ultimos(self):

        _, results = self._call(
            "sp_obtener_ultimos_intentos"
        )

        return results[0] if results else []

    def dashboard(self, id_intento):

        _, results = self._call(
            "sp_obtener_dashboard",
            (id_intento,)
        )

        resumen = (
            results[0][0]
            if results and results[0]
            else None
        )

        contenedores = (
            results[1]
            if len(results) > 1
            else []
        )

        return {
            "resumen": resumen,
            "contenedores": contenedores
        }

    def historico(self, id_intento):

        _, results = self._call(
            "sp_obtener_historico_eventos",
            (id_intento,)
        )

        return results[0] if results else []

    def registrar(
        self,
        id_intento,
        token,
        codigo,
        id_contenedor,
        clave_evento
    ):

        _, results = self._call(
            "sp_registrar_clasificacion",
            (
                id_intento,
                token,
                codigo,
                id_contenedor,
                clave_evento
            )
        )

        return (
            results[0][0]
            if results and results[0]
            else None
        )

    def finalizar(self, id_intento, token):

        _, results = self._call(
            "sp_finalizar_intento",
            (id_intento, token)
        )

        return (
            results[0][0]
            if results and results[0]
            else None
        )

    def cancelar(self, id_intento, token):

        _, results = self._call(
            "sp_cancelar_intento",
            (id_intento, token)
        )

        return (
            results[0][0]
            if results and results[0]
            else None
        )


intentos_repository = IntentosRepository()