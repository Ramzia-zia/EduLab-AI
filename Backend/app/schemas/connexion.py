from typing import Annotated

from pydantic import BaseModel, ConfigDict, StringConstraints


class ConnexionParIdentifiant(BaseModel):
    model_config = ConfigDict(extra="forbid")

    identifiant: Annotated[
        str, StringConstraints(strip_whitespace=True, min_length=1, max_length=64)
    ]
    mot_de_passe: Annotated[str, StringConstraints(min_length=1, max_length=128)]


class ConnexionParIdentifiantReponse(BaseModel):
    jeton_renouvellement: str
