"""Refuse les corps de requête de plus de `taille_max` octets (413)."""
import json
import re

from fastapi.exceptions import HTTPException

from app.config import TAILLE_MAX_FICHIER_OCTETS

_CHEMIN_TELEVERSEMENT = re.compile(r"^/ressources/[0-9a-fA-F-]+/fichiers$")


class LimiteTailleCorps:
    def __init__(
        self,
        app,
        taille_max: int,
        taille_max_televersement: int = TAILLE_MAX_FICHIER_OCTETS,
    ) -> None:
        self.app = app
        self.taille_max = taille_max
        self.taille_max_televersement = taille_max_televersement

    def _limite_pour(self, scope) -> int:
        if (
            scope.get("method") == "POST"
            and _CHEMIN_TELEVERSEMENT.match(scope.get("path", "")) is not None
        ):
            return self.taille_max_televersement
        return self.taille_max

    async def __call__(self, scope, receive, send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        limite = self._limite_pour(scope)

        # Cas 1 : la taille annoncée est déjà trop grande -> on refuse sans rien lire.
        for nom, valeur in scope["headers"]:
            if nom == b"content-length":
                try:
                    trop_gros = int(valeur) > limite
                except ValueError:
                    trop_gros = False
                if trop_gros:
                    await self._refuser(send, limite)
                    return

        # Cas 2 : pas de taille annoncée (envoi par morceaux) -> on compte les octets reçus.
        recu = 0

        async def recevoir():
            nonlocal recu
            message = await receive()
            if message["type"] == "http.request":
                recu += len(message.get("body", b""))
                if recu > limite:
                    # HTTPException de FastAPI : elle traverse la lecture du corps sans devenir un 400.
                    raise HTTPException(status_code=413)
            return message

        await self.app(scope, recevoir, send)

    async def _refuser(self, send, limite: int) -> None:
        unite = f"{limite // (1024 * 1024)} Mo" if limite >= 1024 * 1024 else f"{limite // 1024} ko"
        corps = json.dumps(
            {
                "code": "corps_trop_gros",
                "message": f"Le corps de la requête dépasse {unite}.",
                "details": {"taille_max_octets": limite},
            }
        ).encode()
        await send(
            {
                "type": "http.response.start",
                "status": 413,
                "headers": [(b"content-type", b"application/json"), (b"content-length", str(len(corps)).encode())],
            }
        )
        await send({"type": "http.response.body", "body": corps})
