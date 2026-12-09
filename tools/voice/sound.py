"""Junta frases faladas em um arquivo WAV, com pausas, volume igual e sem estalos."""

import array
import math
import os
import sys
import wave

MAX_SAMPLE = 32767
# Limites do jogo e do que é uma fala de verdade.
MAX_DURATION = 600.0
MIN_RATE = 16000
MAX_RATE = 48000
MAX_PEAK = 0.891  # -1 dB
MIN_LETTERS_PER_SECOND = 5.0
MAX_LETTERS_PER_SECOND = 28.0

_SILENCE = 0.01  # -40 dB
_MARGIN = 0.03
_FADE = 0.005
_BLOCK = 0.05
_GATE = 0.018  # -35 dB
_MIN_LOUDNESS = -32.0
# Pausas dentro da frase: blocos de 10 ms, abaixo de um décimo do volume típico da fala.
_PAUSE_BLOCK = 0.01
_PAUSE_LEVEL = 0.1
_MIN_PAUSE = 0.15
# Quão longe do lugar esperado a pausa de um sinal pode estar: a parte da fala ou o tempo, o maior.
_PAUSE_SHARE = 0.15
_PAUSE_REACH = 0.25


class SoundError(Exception):
    """O som não serve como fala."""


def join(sentences, pauses, rate, loudness):
    """Junta as frases e retorna as amostras e o instante, em milissegundos, em que cada uma começa.

    `pauses` tem o silêncio depois de cada frase, em milissegundos. O da última é o respiro do fim.
    """
    samples = array.array("h")
    starts = []
    for sentence, pause in zip(sentences, pauses):
        voiced = _trim(sentence, rate)
        if not voiced:
            raise SoundError("uma frase saiu sem som")
        starts.append(round(len(samples) * 1000 / rate))
        samples.extend(voiced)
        samples.extend(array.array("h", bytes(2 * int(rate * pause / 1000))))
    _level(samples, rate, loudness)
    return samples, starts


def widen_pauses(samples, rate, wanted, places):
    """Alonga as pausas que a voz já faz dentro de uma frase, nas vírgulas e nos dois-pontos.

    `wanted` tem o silêncio mínimo de cada sinal, em milissegundos, e `places`, onde ele deve cair,
    de 0 a 1 entre o começo e o fim da fala. Cada sinal fica com a maior pausa perto do seu lugar.
    Um sinal sem pausa clara fica como a voz o fez: alongar o silêncio de um "t" no meio da palavra
    soaria como defeito. A entonação continua a da frase inteira. Retorna as amostras e quantas
    pausas foram alongadas.
    """
    if not any(wanted):
        return samples, 0
    size = max(1, int(rate * _PAUSE_BLOCK))
    levels = [
        math.sqrt(sum(sample * sample for sample in samples[start:start + size]) / size)
        for start in range(0, len(samples) - size + 1, size)
    ]
    voiced = sorted(level for level in levels if level > _SILENCE * MAX_SAMPLE)
    if not voiced:
        return samples, 0
    limit = voiced[len(voiced) // 2] * _PAUSE_LEVEL
    spoken = [index for index, level in enumerate(levels) if level >= limit]
    first_block, last_block = spoken[0], spoken[-1]
    pauses = []
    first = None
    for index in range(first_block, last_block + 1):
        if levels[index] < limit:
            first = index if first is None else first
        elif first is not None:
            if (index - first) * _PAUSE_BLOCK >= _MIN_PAUSE:
                pauses.append((first, index - first))
            first = None
    span = last_block - first_block
    reach = max(_PAUSE_REACH / _PAUSE_BLOCK, span * _PAUSE_SHARE)
    inserts = []
    used = -1
    for pause, place in zip(wanted, places):
        center = first_block + span * place
        near = [
            (count, number) for number, (start, count) in enumerate(pauses)
            if number > used and abs(start + count / 2 - center) <= reach
        ]
        if not near:
            continue
        count, used = max(near)
        missing = int(rate * pause / 1000) - count * size
        if missing > 0:
            inserts.append(((pauses[used][0] + count // 2) * size, missing))
    result = array.array("h")
    cursor = 0
    for middle, missing in inserts:
        result.extend(samples[cursor:middle])
        result.extend(array.array("h", bytes(2 * missing)))
        cursor = middle
    result.extend(samples[cursor:])
    return result, len(inserts)


def write(path, samples, rate):
    """Grava de uma vez: quem ler o arquivo nunca o encontra pela metade."""
    data = samples if sys.byteorder == "little" else array.array("h", samples)
    if data is not samples:
        data.byteswap()
    temporary = path + ".tmp"
    with wave.open(temporary, "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(data.tobytes())
    os.replace(temporary, path)


def read(path):
    """Retorna as amostras e a frequência. Só aceita o que o gerador grava: mono, 16 bits."""
    try:
        with wave.open(path, "rb") as file:
            if file.getnchannels() != 1 or file.getsampwidth() != 2:
                raise SoundError("deve ser mono, com 16 bits")
            rate = file.getframerate()
            samples = array.array("h")
            samples.frombytes(file.readframes(file.getnframes()))
    except (OSError, EOFError, wave.Error) as error:
        raise SoundError("não é um WAV legível: %s" % error) from error
    if sys.byteorder != "little":
        samples.byteswap()
    return samples, rate


def find_problems(samples, rate, text):
    """O que há de errado com uma fala gravada. Uma lista vazia é uma fala aceita."""
    problems = []
    if not MIN_RATE <= rate <= MAX_RATE:
        problems.append("frequência de %d Hz, fora de %d a %d" % (rate, MIN_RATE, MAX_RATE))
    duration = len(samples) / rate
    if duration > MAX_DURATION:
        problems.append("%.0f s, acima do máximo de %.0f" % (duration, MAX_DURATION))
    pace = len(text) / duration if duration > 0 else math.inf
    if not MIN_LETTERS_PER_SECOND <= pace <= MAX_LETTERS_PER_SECOND:
        problems.append("%.1f letras por segundo: cortada ou arrastada" % pace)
    level = measure(samples, rate)
    if level < _MIN_LOUDNESS:
        problems.append("baixa demais, %.1f dB" % level)
    if sum(abs(sample) >= MAX_SAMPLE for sample in samples) > 10:
        problems.append("distorcida: passa do volume máximo")
    return problems


def measure(samples, rate):
    """Volume da voz em dB, sem contar as pausas."""
    size = max(1, int(rate * _BLOCK))
    powers = []
    for start in range(0, len(samples), size):
        block = samples[start:start + size]
        power = sum(sample * sample for sample in block) / len(block) / MAX_SAMPLE ** 2
        if power > _GATE ** 2:
            powers.append(power)
    return 10.0 * math.log10(sum(powers) / len(powers)) if powers else -math.inf


def _trim(samples, rate):
    """Tira o silêncio das pontas e suaviza o corte."""
    limit = int(_SILENCE * MAX_SAMPLE)
    first = next((i for i, sample in enumerate(samples) if abs(sample) > limit), None)
    if first is None:
        return array.array("h")
    last = next(i for i in range(len(samples) - 1, -1, -1) if abs(samples[i]) > limit)
    margin = int(rate * _MARGIN)
    trimmed = array.array("h", samples[max(0, first - margin):last + 1 + margin])
    fade = min(int(rate * _FADE), len(trimmed) // 2)
    for index in range(fade):
        trimmed[index] = int(trimmed[index] * index / fade)
        trimmed[-1 - index] = int(trimmed[-1 - index] * index / fade)
    return trimmed


def _level(samples, rate, loudness):
    """Leva a voz ao volume pedido, sem passar do pico."""
    level = measure(samples, rate)
    if math.isinf(level):
        # Baixa demais até para ser medida: fica para quem confere a fala.
        return
    peak = max(abs(sample) for sample in samples) / MAX_SAMPLE
    gain = min(10.0 ** ((loudness - level) / 20.0), MAX_PEAK / peak)
    for index, sample in enumerate(samples):
        samples[index] = int(sample * gain)
