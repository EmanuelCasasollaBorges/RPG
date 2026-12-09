"""Acha em uma campanha tudo que o mestre fala, com os mesmos textos que o jogo procura."""

import json
import os

DEFAULT_LANGUAGE = "pt_BR"
DEFAULT_STYLE = "calm"
# As mesmas de `src/narration/narration_schema.gd`.
STYLES = ("calm", "mystery", "suspense", "danger", "discovery", "victory", "tragedy", "ending")

_ENDINGS = ".!?…"
_CLOSERS = "\"'”’»)"


class CampaignError(Exception):
    """A campanha não pôde ser lida."""


class Line:
    """Um texto falado: de onde vem, em que idioma e com que estilo."""

    def __init__(self, line_id, text, language, style):
        self.id = line_id
        self.text = text
        self.language = language
        self.style = style


def read_campaign(directory):
    """Retorna as falas, na ordem dos arquivos, e os avisos. Um texto repetido é uma fala só."""
    tips_path = os.path.join(directory, "tips.json")
    if not os.path.isfile(os.path.join(directory, "campaign.json")) and os.path.isfile(tips_path):
        collector = _Collector(DEFAULT_LANGUAGE)
        for tip in _read_json(tips_path):
            if tip.get("important"):
                collector.add("tips/" + tip["id"], tip["text"], None)
        return collector.lines, collector.notices
    main = _read_json(os.path.join(directory, "campaign.json"))
    if not isinstance(main, dict):
        raise CampaignError("campaign.json: deve ser um objeto.")
    collector = _Collector(main.get("language", DEFAULT_LANGUAGE))
    for narration in _read_collection(directory, "narrations"):
        path = "narrations/%s" % narration.get("id")
        collector.add(path, narration.get("text"), narration.get("voice"))
        for index, shot in enumerate(narration.get("shots", [])):
            collector.add("%s/%d" % (path, index + 1), shot.get("text"), shot.get("voice"))
    for encounter in _read_collection(directory, "encounters"):
        path = "encounters/%s" % encounter.get("id")
        collector.add(path, encounter.get("description"), encounter.get("voice"))
    for collection in ("camps", "inns"):
        for place in _read_collection(directory, collection):
            for night in place.get("nights", []):
                path = "%s/%s/%s" % (collection, place.get("id"), night.get("id"))
                collector.add(path, night.get("text"), night.get("voice"))
    # O efeito `narrate` pode estar dentro de qualquer coisa.
    for collection in sorted(os.listdir(directory)):
        if os.path.isdir(os.path.join(directory, collection)) and collection != "voice":
            for element in _read_collection(directory, collection):
                collector.add_effects("%s/%s" % (collection, element.get("id")), element)
    return collector.lines, collector.notices


def split_sentences(text):
    """Letra em que começa cada frase, pela mesma regra de `Speech.split`."""
    starts = []
    is_start = True
    for index, letter in enumerate(text):
        if is_start and not letter.isspace():
            starts.append(index)
            is_start = False
        elif letter.isspace() and not is_start:
            is_start = letter == "\n" or _ends_sentence(text, index - 1)
    return starts or [0]


def _ends_sentence(text, index):
    while index > 0 and text[index] in _CLOSERS:
        index -= 1
    return text[index] in _ENDINGS


class _Collector:
    def __init__(self, language):
        self.lines = []
        self.notices = []
        self._language = language
        self._known = {}

    def add(self, path, text, voice):
        voice = voice or {}
        # Com gravação própria, ou calada de propósito, não há o que gerar.
        if not text or voice.get("off") or voice.get("file"):
            return
        line = Line(
            path, text, voice.get("language") or self._language, voice.get("style", DEFAULT_STYLE)
        )
        known = self._known.get((line.language, text))
        if known is None:
            self._known[(line.language, text)] = line
            self.lines.append(line)
        elif known.style != line.style:
            self.notices.append(
                "%s e %s têm o mesmo texto com estilos diferentes: vale '%s'."
                % (known.id, path, known.style)
            )

    def add_effects(self, path, value):
        if isinstance(value, dict):
            if isinstance(value.get("narrate"), str):
                number = sum(line.id.startswith(path + "/narrate") for line in self.lines) + 1
                self.add("%s/narrate%d" % (path, number), value["narrate"], value.get("voice"))
            for child in value.values():
                self.add_effects(path, child)
        elif isinstance(value, list):
            for child in value:
                self.add_effects(path, child)


def _read_collection(directory, collection):
    folder = os.path.join(directory, collection)
    elements = []
    if not os.path.isdir(folder):
        return elements
    for name in sorted(os.listdir(folder)):
        if name.lower().endswith(".json"):
            data = _read_json(os.path.join(folder, name))
            elements += [
                element for element in (data if isinstance(data, list) else [data])
                if isinstance(element, dict)
            ]
    return elements


def _read_json(path):
    try:
        with open(path, encoding="utf-8") as file:
            return json.load(file)
    except (OSError, ValueError) as error:
        raise CampaignError("%s: %s" % (path, error)) from error
