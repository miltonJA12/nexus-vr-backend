from uuid import UUID

from pydantic import BaseModel, Field


class IntentoCreado(BaseModel):

    id_intento: int
    token: str


class ClasificacionRequest(BaseModel):

    codigo: str = Field(
        pattern=r"^(ESF|CUB|PIR|HEX)-0[1-5]$"
    )

    id_contenedor: int = Field(
        ge=1,
        le=4
    )

    clave_evento: UUID