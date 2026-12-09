"""Tecnologias que transformam uma frase em som. O resto do gerador não sabe qual está em uso.

Uma tecnologia tem `say(text, settings)`, que retorna as amostras de 16 bits, mono, e a frequência.
Para usar outra, escreva a classe e a inclua em `ENGINES`.
"""

import array
import math
import os
import sys


class EngineError(Exception):
    """A tecnologia não está instalada ou não conseguiu falar."""


class Piper:
    """Piper 1.x, instalado à parte. Ver README.md."""

    def __init__(self, voice, models):
        try:
            from piper_tts import PiperVoice, SynthesisConfig
        except ImportError as error:
            raise EngineError(
                "o Piper não está instalado neste Python. Ver tools/voice/README.md."
            ) from error
        path = os.path.join(models, voice["model"] + ".onnx")
        if not os.path.isfile(path):
            raise EngineError("falta a voz %s. Ver tools/voice/README.md." % path)
        self._config = SynthesisConfig
        self._voice = PiperVoice.load(path)

    def say(self, text, settings):
        config = self._config(
            length_scale=1.0 / settings["speed"],
            noise_scale=settings["variation"],
            noise_w_scale=settings["rhythm"],
            # O volume é igualado depois, na fala inteira.
            normalize_audio=False,
        )
        samples = array.array("h")
        rate = 0
        for chunk in self._voice.synthesize(text, syn_config=config):
            samples.frombytes(chunk.audio_int16_bytes)
            rate = chunk.sample_rate
        if sys.byteorder != "little":
            samples.byteswap()
        if not samples:
            raise EngineError("nenhum som para: %s" % text)
        return samples, rate


class Beep:
    """Um apito do tamanho da frase. Serve para conferir o gerador, as legendas e as cenas sem
    instalar nada. Não é uma voz."""

    RATE = 22050
    LETTERS_PER_SECOND = 15.0

    def __init__(self, voice, models):
        pass

    def say(self, text, settings):
        duration = max(0.3, len(text) / self.LETTERS_PER_SECOND / settings["speed"])
        step = 2.0 * math.pi * 140.0 / self.RATE
        return array.array("h", (
            int(6000 * math.sin(index * step)) for index in range(int(duration * self.RATE))
        )), self.RATE


ENGINES = {"piper": Piper, "beep": Beep}
