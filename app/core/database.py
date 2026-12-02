from contextlib import contextmanager
from threading import Lock

from mysql.connector import pooling

from app.core.config import settings


class Database:

    def __init__(self):
        self._pool = None
        self._lock = Lock()

    def initialize(self):

        with self._lock:

            if self._pool is not None:
                return

            if not settings.db_password:
                raise RuntimeError(
                    "DB_PASSWORD no configurada"
                )

            self._pool = pooling.MySQLConnectionPool(
                pool_name="nexus_vr_pool",
                pool_size=settings.db_pool_size,
                pool_reset_session=True,

                host=settings.db_host,
                port=settings.db_port,
                database=settings.db_name,
                user=settings.db_user,
                password=settings.db_password,

                connection_timeout=settings.db_connect_timeout,
                autocommit=True,

                charset="utf8mb4",
                time_zone="+00:00",

                ssl_disabled=False,
                ssl_ca=settings.db_ssl_ca,
                ssl_verify_cert=True,
                ssl_verify_identity=True
            )

    @contextmanager
    def connection(self):

        self.initialize()

        connection = self._pool.get_connection()

        try:
            yield connection

        finally:
            connection.close()

    def check_connection(self):

        with self.connection() as connection:

            cursor = connection.cursor()

            try:
                cursor.execute("SELECT 1")
                result = cursor.fetchone()

                return result == (1,)

            finally:
                cursor.close()


database = Database()