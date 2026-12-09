"""Índice das vozes de uma campanha em um idioma: o registro do gerador e o que o jogo lê.

O formato é o de `src/narration/voice_book.gd`. Os campos `recipe`, `sum` e `style` são só do gerador.
"""

import hashlib
import json
import os

FORMAT = 1


class BrokenIndexError(Exception):
    """O índice existe e não pode ser usado."""


class VoiceIndex:
    def __init__(self, campaign, language):
        self.folder = os.path.join(campaign, "voice", language)
        self.path = os.path.join(self.folder, "index.json")
        self.lines = {}
        if not os.path.exists(self.path):
            return
        try:
            with open(self.path, encoding="utf-8") as file:
                data = json.load(file)
            if data["format"] != FORMAT or not isinstance(data["lines"], dict):
                raise ValueError("formato desconhecido")
            for entry in data["lines"].values():
                entry["file"], entry["id"]  # noqa: B018  Os dois são indispensáveis.
        except (OSError, ValueError, KeyError, TypeError) as error:
            # Começar do zero apagaria o registro. Quem mantém a campanha decide.
            raise BrokenIndexError("%s: %s" % (self.path, error)) from error
        self.lines = data["lines"]

    def save(self, voice):
        """Grava de uma vez, com uma fala por linha, na ordem dos identificadores."""
        os.makedirs(self.folder, exist_ok=True)
        entries = sorted(self.lines.items(), key=lambda item: (item[1]["id"], item[0]))
        rows = ",\n".join(
            "    %s: %s" % (json.dumps(key), json.dumps(entry, ensure_ascii=False))
            for key, entry in entries
        )
        content = '{\n  "format": %d,\n  "voice": %s,\n  "lines": {\n%s\n  }\n}\n' % (
            FORMAT, json.dumps(voice, ensure_ascii=False), rows
        )
        temporary = self.path + ".tmp"
        with open(temporary, "w", encoding="utf-8") as file:
            file.write(content)
        os.replace(temporary, self.path)

    def get_file(self, entry):
        return os.path.join(self.folder, entry["file"])

    def is_untouched(self, entry):
        """Falso se alguém trocou ou editou o arquivo que o gerador fez."""
        path = self.get_file(entry)
        return os.path.isfile(path) and get_sum(path) == entry.get("sum")


def get_key(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def get_sum(path):
    with open(path, "rb") as file:
        return hashlib.sha256(file.read()).hexdigest()[:16]
