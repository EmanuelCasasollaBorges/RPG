#!/usr/bin/env python3
"""Gera a voz do mestre para as campanhas. Ferramenta de desenvolvimento: não vai no jogo.

    python3 narrator.py status             o que falta, o que mudou e o que sobra
    python3 narrator.py generate           gera só o que falta ou mudou
    python3 narrator.py check              confere cada arquivo do índice
    python3 narrator.py sample             amostras dos estilos, para ouvir e comparar

Sem dizer a campanha, vale para todas as de `campaigns`. Ver README.md.
"""

import argparse
import hashlib
import json
import os
import re
import sys

import campaign_texts
import engines
import sound
import voice_index

_HERE = os.path.dirname(os.path.abspath(__file__))
_CAMPAIGNS = os.path.join(_HERE, "..", "..", "campaigns")
_SETTINGS = (
    "speed", "variation", "rhythm", "tone", "comma_pause", "colon_pause", "sentence_pause",
    "paragraph_pause", "end_pause",
)
# Sinais que pedem uma pausa dentro da frase, e a opção que diz quanto.
_CLAUSE_MARKS = {",": "comma_pause", ":": "colon_pause", ";": "colon_pause", "—": "colon_pause"}

READY = "pronta"
MISSING = "sem voz"
CHANGED = "texto mudou"
OUTDATED = "voz ou estilo mudou"
EDITED = "arquivo editado à mão"
PENDING = (MISSING, CHANGED, OUTDATED)


class ConfigError(Exception):
    """As opções de voz não servem."""


class Voice:
    """A voz de um idioma: tecnologia, modelo e o que cada estilo significa."""

    def __init__(self, language, config, models, engine=None):
        self.language = language
        self._config = dict(config)
        if engine is not None:
            self._config["engine"] = engine
        self._models = models
        self._engine = None
        # Pausas pedidas dentro das frases e pausas alongadas.
        self.clauses = [0, 0]
        if self._config.get("engine") not in engines.ENGINES:
            raise ConfigError("%s: tecnologia desconhecida" % language)
        for style in campaign_texts.STYLES:
            settings = self.get_settings(style)
            if any(not isinstance(settings.get(name), (int, float)) for name in _SETTINGS):
                raise ConfigError("%s: faltam opções no estilo '%s'" % (language, style))

    @property
    def name(self):
        engine = self._config["engine"]
        return "%s %s" % (engine, self._config["model"]) if engine != "beep" else engine

    def get_tone(self):
        return self._config["tone"]

    def get_settings(self, style):
        if style not in self._config["styles"]:
            raise ConfigError("%s: estilo '%s' desconhecido" % (self.language, style))
        return {**self._config["defaults"], **self._config["styles"][style]}

    def get_recipe(self, style, sentences, tone=None, speed=1.0):
        """Muda quando qualquer coisa que se ouve muda."""
        parts = [
            self.name, self._config["tone"] if tone is None else tone, self._config["loudness"],
            self.get_settings(style), sentences,
        ]
        # A voz do mestre não tem `speed`: as receitas antigas continuam valendo.
        if speed != 1.0:
            parts.append(speed)
        content = json.dumps(parts, sort_keys=True, ensure_ascii=False)
        return hashlib.sha256(content.encode("utf-8")).hexdigest()[:16]

    def say(self, text, style, sentences, tone=None, speed=1.0):
        """Fala uma frase por vez, para saber onde cada uma começa. Retorna som, frequência e
        marcas. `tone` troca o grave da voz, e `speed` o ritmo: assim falam os NPCs."""
        if self._engine is None:
            self._engine = engines.ENGINES[self._config["engine"]](self._config, self._models)
        settings = dict(self.get_settings(style))
        settings["speed"] *= speed
        # Tocado mais devagar, o som fica mais grave. A fala é gerada mais depressa na mesma medida,
        # e o ritmo continua o pedido.
        tone = (self._config["tone"] if tone is None else tone) * settings["tone"]
        spoken = dict(settings, speed=settings["speed"] / tone)
        parts = []
        rate = 0
        for sentence in sentences:
            samples, rate = self._engine.say(sentence, spoken)
            # O som ainda vai ficar mais lento: a pausa é pedida mais curta na mesma medida.
            clauses = find_clauses(sentence)
            wanted = [settings[option] * tone for option, _place in clauses]
            if any(wanted):
                samples, widened = sound.widen_pauses(
                    samples, rate, wanted, [place for _option, place in clauses]
                )
                self.clauses[0] += sum(pause > 0 for pause in wanted)
                self.clauses[1] += widened
            parts.append(samples)
        rate = round(rate * tone)
        letters = campaign_texts.split_sentences(text)
        samples, starts = sound.join(
            parts, _list_pauses(text, letters, settings), rate, self._config["loudness"]
        )
        return samples, rate, [[start, letter] for start, letter in zip(starts, letters)]


class Job:
    """As falas de uma campanha em um idioma, comparadas com o índice."""

    def __init__(self, campaign, voice, lines):
        self.campaign = campaign
        self.voice = voice
        self.lines = lines
        self.index = voice_index.VoiceIndex(campaign, voice.language)
        self._words = _read_pronunciation(self.index.folder)
        keys = {voice_index.get_key(line.text) for line in lines}
        self.leftovers = [key for key in self.index.lines if key not in keys]
        self._old_ids = {self.index.lines[key]["id"] for key in self.leftovers}

    def get_state(self, line):
        entry = self.index.lines.get(voice_index.get_key(line.text))
        if entry is None or not os.path.isfile(self.index.get_file(entry)):
            return CHANGED if entry is None and line.id in self._old_ids else MISSING
        if not self.index.is_untouched(entry):
            return EDITED
        recipe = self.voice.get_recipe(
            line.style, self.get_sentences(line.text), *_get_cast(line)
        )
        return READY if entry.get("recipe") == recipe else OUTDATED

    def generate(self, line):
        """Faz a voz de uma fala e já a anota: se o gerador parar, o que foi feito fica."""
        key = voice_index.get_key(line.text)
        name = "%s_%s.wav" % (re.sub(r"[^A-Za-z0-9]+", "_", line.id).strip("_"), key[:8])
        path = os.path.join(self.index.folder, name)
        known = self.index.lines.get(key)
        if os.path.exists(path) and (known is None or known["file"] != name):
            raise sound.SoundError("já existe um %s que não está no índice" % name)
        sentences = self.get_sentences(line.text)
        samples, rate, marks = self.voice.say(line.text, line.style, sentences, *_get_cast(line))
        problems = sound.find_problems(samples, rate, line.text)
        if problems:
            raise sound.SoundError("; ".join(problems))
        os.makedirs(self.index.folder, exist_ok=True)
        sound.write(path, samples, rate)
        self.index.lines[key] = {
            "id": line.id, "file": name, "duration": round(len(samples) * 1000 / rate),
            "marks": marks, "style": line.style,
            "recipe": self.voice.get_recipe(line.style, sentences, *_get_cast(line)),
            "sum": voice_index.get_sum(path),
        }
        self.index.save(self.voice.name)

    def prune(self):
        """Tira do índice os textos que a campanha não tem mais. Só apaga arquivos que o gerador fez
        e ninguém mudou. Retorna os que ficaram."""
        kept = []
        for key in self.leftovers:
            entry = self.index.lines.pop(key)
            path = self.index.get_file(entry)
            if self.index.is_untouched(entry):
                os.remove(path)
            elif os.path.isfile(path):
                kept.append(entry["file"])
        if self.leftovers:
            self.index.save(self.voice.name)
        self.leftovers = []
        return kept

    def find_problems(self):
        """Confere o que está gravado, sem a tecnologia de voz."""
        texts = {voice_index.get_key(line.text): line.text for line in self.lines}
        problems = []
        for key, entry in self.index.lines.items():
            if key in texts:
                problems += [
                    "%s: %s" % (entry["file"], problem)
                    for problem in self._check(entry, texts[key])
                ]
        return problems

    def _check(self, entry, text):
        path = self.index.get_file(entry)
        if not os.path.isfile(path):
            return ["o arquivo não existe"]
        try:
            samples, rate = sound.read(path)
        except sound.SoundError as error:
            return [str(error)]
        problems = sound.find_problems(samples, rate, text)
        duration = len(samples) * 1000 / rate
        if abs(duration - entry.get("duration", 0)) > 2:
            problems.append("dura %.0f ms, e o índice diz %s" % (duration, entry.get("duration")))
        marks = entry.get("marks", [])
        times = [mark[0] for mark in marks]
        if [mark[1] for mark in marks] != campaign_texts.split_sentences(text):
            problems.append("as marcas não são as das frases do texto")
        elif times != sorted(set(times)) or times[0] < 0 or times[-1] >= duration:
            problems.append("as marcas estão fora do tempo")
        return problems

    def get_sentences(self, text):
        """As frases como a voz deve lê-las."""
        starts = campaign_texts.split_sentences(text)
        ends = starts[1:] + [len(text)]
        return [self._pronounce(text[start:end].strip()) for start, end in zip(starts, ends)]

    def _pronounce(self, sentence):
        for word, spoken in self._words.items():
            sentence = re.sub(r"(?<!\w)%s(?!\w)" % re.escape(word), lambda _: spoken, sentence)
        # Fonemas escritos à mão perdem a pontuação que vem logo depois: ela entra no bloco.
        return re.sub(r"\s*\]\]\s*([,;:.!?]+)", r"\1 ]]", sentence)


def _get_cast(line):
    """Grave e ritmo de quem fala. O mestre usa os de narrator.json."""
    if not line.cast:
        return None, 1.0
    return line.cast.get("tone"), line.cast.get("speed", 1.0)


def _read_cast(campaign):
    """Vozes dos NPCs da campanha, em cast.json."""
    path = os.path.join(_HERE, "cast.json")
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as file:
        cast = json.load(file)
    name = os.path.basename(os.path.normpath(campaign))
    return cast.get("campaigns", {}).get(name, {})


def find_clauses(sentence):
    """Cada pausa pedida dentro da frase: a opção que diz quanto e onde ela cai, de 0 a 1, contando
    as letras. A pontuação do fim não conta."""
    inner = sentence.rstrip(" .!?…\"'”»]")
    total = max(1, sum(letter.isalnum() for letter in sentence))
    clauses = []
    letters = 0
    for mark in inner:
        letters += mark.isalnum()
        if mark in _CLAUSE_MARKS:
            clauses.append((_CLAUSE_MARKS[mark], letters / total))
    return clauses


def _list_pauses(text, letters, settings):
    """Silêncio depois de cada frase. O de um parágrafo é maior."""
    pauses = []
    for start, end in zip(letters, letters[1:]):
        is_paragraph = "\n" in text[start:end]
        pauses.append(settings["paragraph_pause" if is_paragraph else "sentence_pause"])
    return pauses + [settings["end_pause"]]


def _read_pronunciation(folder):
    """Palavras que a voz lê errado e como escrevê-las para ela. As legendas não mudam."""
    path = os.path.join(folder, "pronunciation.json")
    if not os.path.exists(path):
        return {}
    try:
        with open(path, encoding="utf-8") as file:
            words = json.load(file)
    except (OSError, ValueError) as error:
        raise ConfigError("%s: %s" % (path, error)) from error
    if not isinstance(words, dict) or not all(isinstance(value, str) for value in words.values()):
        raise ConfigError("%s: deve ligar cada palavra a outra" % path)
    return words


def open_jobs(campaign, config, models, engine=None):
    """Retorna um trabalho por idioma da campanha, e os avisos."""
    lines, notices = campaign_texts.read_campaign(campaign, _read_cast(campaign))
    jobs = []
    for language in sorted({line.language for line in lines}):
        if language not in config["voices"]:
            notices.append("%s: nenhuma voz escolhida em narrator.json." % language)
            continue
        voice = Voice(language, config["voices"][language], models, engine)
        jobs.append(Job(campaign, voice, [line for line in lines if line.language == language]))
    return jobs, notices


def run_status(job, options, report):
    states = {}
    for line in job.lines:
        states.setdefault(job.get_state(line), []).append(line.id)
    letters = sum(len(line.text) for line in job.lines)
    report.say("%d falas, %d letras, perto de %.0f min." % (len(job.lines), letters, letters / 840))
    for state in PENDING + (EDITED,):
        for line_id in states.get(state, []):
            report.say("  %s: %s" % (state, line_id))
    report.say(", ".join("%s: %d" % (state, len(ids)) for state, ids in states.items()) + ".")
    if job.leftovers:
        report.say("Sem uso na campanha: %d. `generate --prune` as tira." % len(job.leftovers))
    files = [job.index.get_file(entry) for entry in job.index.lines.values()]
    size = sum(os.path.getsize(path) for path in files if os.path.isfile(path))
    if size:
        duration = sum(entry.get("duration", 0) for entry in job.index.lines.values())
        report.say("Gravado: %.1f MB, %.1f min." % (size / 1e6, duration / 60000))


def run_generate(job, options, report):
    pending = [
        line for line in job.lines
        if line.id.startswith(options.only) and job.get_state(line) in PENDING
    ]
    done = 0
    for number, line in enumerate(pending, 1):
        try:
            job.generate(line)
            done += 1
            report.say("  [%d de %d] %s" % (number, len(pending), line.id))
        except sound.SoundError as error:
            # Uma fala ruim não impede as outras.
            report.fail("%s: %s" % (line.id, error))
    left = sum(job.get_state(line) in PENDING for line in job.lines)
    report.say("Geradas: %d. Ainda sem voz: %d." % (done, left))
    if options.prune:
        count = len(job.leftovers)
        kept = job.prune()
        report.say("Tiradas do índice: %d." % count)
        for name in kept:
            report.say("  %s foi editado à mão e ficou na pasta." % name)


def run_check(job, options, report):
    for problem in job.find_problems():
        report.fail(problem)
    for line in job.lines:
        if job.get_state(line) in PENDING:
            report.fail("%s: %s" % (line.id, job.get_state(line)))


def run_sample(job, options, report):
    """Amostras para comparar: cada estilo diz uma fala da campanha e o mesmo texto, em cada grave
    de `sample_lines.json`. `demos/voice_samples` as toca com a música e as legendas do jogo."""
    with open(options.lines, encoding="utf-8") as file:
        choice = json.load(file)
    campaign = os.path.basename(os.path.normpath(job.campaign))
    picked = choice.get("campaigns", {}).get(campaign, {})
    folder = os.path.join(
        options.out, re.sub(r"[^A-Za-z0-9]+", "_", job.voice.name).strip("_"), campaign
    )
    os.makedirs(folder, exist_ok=True)
    lines = {line.id: line for line in job.lines}
    samples = []
    for style in campaign_texts.STYLES:
        line = lines.get(picked.get(style, ""))
        if line is None:
            fitting = [one for one in job.lines if one.style == style and len(one.text) <= 260]
            line = max(fitting, key=lambda one: len(one.text)) if fitting else None
        texts = [("campaign", line.id, line.text)] if line else []
        for kind, line_id, text in texts + [("shared", "", choice["shared"])]:
            sentences = job.get_sentences(text)
            files = {}
            for tone in choice["tones"]:
                sound_samples, rate, marks = job.voice.say(text, style, sentences, tone["tone"])
                name = "%s_%s_%s.wav" % (style, kind, tone["id"])
                sound.write(os.path.join(folder, name), sound_samples, rate)
                files[tone["id"]] = {
                    "file": name, "duration": round(len(sound_samples) * 1000 / rate),
                    "subtitles": _list_subtitles(text, marks),
                }
            samples.append({
                "style": style, "kind": kind, "line": line_id, "text": text, "files": files,
            })
            report.say("  %s, %s: %s" % (style, kind, line_id or "mesmo texto"))
    tones = [tone["tone"] for tone in choice["tones"]]
    voice_tone = job.voice.get_tone()
    default = choice["tones"][min(range(len(tones)), key=lambda i: abs(tones[i] - voice_tone))]
    content = {
        "format": 1, "voice": job.voice.name, "campaign": campaign, "tones": choice["tones"],
        "default_tone": default["id"], "samples": samples,
    }
    with open(os.path.join(folder, "samples.json"), "w", encoding="utf-8") as file:
        json.dump(content, file, ensure_ascii=False, indent=1)
    asked, widened = job.voice.clauses
    report.say("Amostras: %d arquivos em %s." % (len(samples) * len(tones), folder))
    report.say("Pausas pedidas dentro das frases: %d. Alongadas: %d." % (asked, widened))


def _list_subtitles(text, marks):
    """O começo de cada frase, como uma campanha escreve as legendas de uma gravação própria."""
    starts = [mark[1] for mark in marks] + [len(text)]
    return [
        {"at": mark[0], "text": text[start:end].strip()}
        for mark, start, end in zip(marks, starts, starts[1:])
    ]


class Report:
    """O que foi feito, na tela e, se pedido, em um arquivo."""

    def __init__(self):
        self.rows = []
        self.failures = 0

    def say(self, text):
        self.rows.append(text)
        print(text, flush=True)

    def fail(self, text):
        self.failures += 1
        self.say("  ERRO: " + text)


_COMMANDS = {
    "status": run_status, "generate": run_generate, "check": run_check, "sample": run_sample
}


def main(arguments=None):
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("command", choices=list(_COMMANDS))
    parser.add_argument("campaigns", nargs="*", help="pastas das campanhas")
    parser.add_argument("--only", default="", metavar="INÍCIO", help="só os identificadores assim")
    parser.add_argument("--prune", action="store_true", help="tira as falas que a campanha não tem")
    parser.add_argument("--report", metavar="ARQUIVO", help="grava o relatório")
    parser.add_argument("--config", default=os.path.join(_HERE, "narrator.json"))
    parser.add_argument("--models", default=os.path.join(_HERE, "models"), help="pasta das vozes")
    parser.add_argument("--model", help="outra voz, para comparar com `sample`")
    parser.add_argument("--engine", choices=list(engines.ENGINES), help="outra tecnologia")
    parser.add_argument("--out", default=os.path.join(_HERE, "samples"), help="pasta dos exemplos")
    parser.add_argument(
        "--lines", default=os.path.join(_HERE, "sample_lines.json"), help="o que as amostras dizem"
    )
    options = parser.parse_args(arguments)
    if options.model and options.command != "sample":
        parser.error("--model só vale com `sample`; a voz do jogo fica em narrator.json")

    report = Report()
    campaigns = options.campaigns or [
        os.path.join(_CAMPAIGNS, name) for name in sorted(os.listdir(_CAMPAIGNS))
        if os.path.isfile(os.path.join(_CAMPAIGNS, name, "campaign.json"))
    ]
    try:
        with open(options.config, encoding="utf-8") as file:
            config = json.load(file)
        for voice in config["voices"].values():
            voice["model"] = options.model or voice["model"]
        for campaign in campaigns:
            jobs, notices = open_jobs(campaign, config, options.models, options.engine)
            for notice in notices:
                report.say("AVISO: " + notice)
            for job in jobs:
                name = os.path.basename(os.path.normpath(campaign))
                report.say("%s, %s, %s" % (name, job.voice.language, job.voice.name))
                _COMMANDS[options.command](job, options, report)
    except (
        campaign_texts.CampaignError, voice_index.BrokenIndexError, ConfigError,
        engines.EngineError, OSError, ValueError, KeyError,
    ) as error:
        report.fail("%s: %s" % (type(error).__name__, error))
    if report.failures:
        report.say("Problemas: %d." % report.failures)
    if options.report:
        with open(options.report, "w", encoding="utf-8") as file:
            file.write("\n".join(report.rows) + "\n")
    return 1 if report.failures else 0


if __name__ == "__main__":
    sys.exit(main())
