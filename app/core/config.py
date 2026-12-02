import os
from dataclasses import dataclass
from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class Settings:

    app_name: str = os.getenv(
        "APP_NAME", "NEXUS VR Backend"
    )

    app_env: str = os.getenv("APP_ENV", "production")

    app_host: str = os.getenv("APP_HOST", "127.0.0.1")

    app_port: int = int(os.getenv("APP_PORT", "8000"))

    db_host: str = os.getenv(
        "DB_HOST",
        "vr-mysql.cwlsoel6mf3z.us-east-1.rds.amazonaws.com"
    )

    db_port: int = int(os.getenv("DB_PORT", "3306"))

    db_name: str = os.getenv(
        "DB_NAME", "interaccion_virtual"
    )

    db_user: str = os.getenv("DB_USER", "vr_api")

    db_password: str = os.getenv("DB_PASSWORD", "")

    db_pool_size: int = int(
        os.getenv("DB_POOL_SIZE", "5")
    )

    db_connect_timeout: int = int(
        os.getenv("DB_CONNECT_TIMEOUT", "10")
    )

    db_ssl_ca: str = os.getenv(
        "DB_SSL_CA",
        "/home/ubuntu/nexus-vr/certs/global-bundle.pem"
    )

    allowed_origins: tuple[str, ...] = tuple(
        origin.strip()
        for origin in os.getenv(
            "ALLOWED_ORIGINS",
            "https://miltonja12.github.io"
        ).split(",")
        if origin.strip()
    )


settings = Settings()