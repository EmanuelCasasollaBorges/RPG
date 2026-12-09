class_name Speech
extends RefCounted
## Uma fala do mestre: o texto, dividido em frases, e o ponto em que ela está.
##
## Criada e conduzida só pelo `NarrationManager`. Quem mostra o texto a acompanha. Sem voz, o relógio
## é o de quem lê em silêncio.

signal ended

enum State { WAITING, SPEAKING, PAUSED, ENDED }

## Tempo de leitura: uma base e mais um pouco por letra, com folga para quem lê da sala.
const READING_BASE := 1.6
const READING_PER_LETTER := 0.06

const _ENDINGS := ".!?…"
const _CLOSERS := "\"'”’»)"

var text := ""
var state := State.WAITING
## Som da fala, ou `null` se ela for só escrita.
var stream: AudioStream
var priority := 0
var duck := "normal"
## Em segundos.
var duration := 0.0
var position := 0.0

## Letra do texto em que cada frase começa, e o instante em que é dita.
var _letters: Array[int] = []
var _times: Array[float] = []


## Com `times` vazio, o tempo é repartido pelas letras de cada frase.
func _init(
	spoken_text: String, total_time: float, letters: Array[int] = [], times: Array[float] = []
) -> void:
	text = spoken_text
	duration = total_time
	_letters = letters if not letters.is_empty() else split(text)
	_times = times
	if _times.size() != _letters.size():
		_times = []
		for letter in _letters:
			_times.append(duration * letter / maxi(text.length(), 1))


func has_voice() -> bool:
	return stream != null


func is_over() -> bool:
	return state == State.ENDED


## Frase que está sendo dita.
func get_phrase() -> int:
	var phrase := 0
	while phrase + 1 < _times.size() and position >= _times[phrase + 1]:
		phrase += 1
	return phrase


func get_phrase_count() -> int:
	return _letters.size()


func get_phrase_text(phrase: int) -> String:
	return text.substr(_letters[phrase], _get_end(phrase) - _letters[phrase]).strip_edges()


## Primeira letra da frase, no texto.
func get_phrase_letter(phrase: int) -> int:
	return _letters[phrase]


## Instante em que a frase começa, em segundos.
func get_phrase_time(phrase: int) -> float:
	return _times[phrase]


## Quanto da frase atual já foi dito, de 0 a 1.
func get_phrase_progress() -> float:
	var phrase := get_phrase()
	var end := _times[phrase + 1] if phrase + 1 < _times.size() else duration
	return clampf(inverse_lerp(_times[phrase], end, position), 0.0, 1.0) if end > _times[phrase] else 1.0


## Letra do texto que está sendo dita. Dentro de uma frase, é uma estimativa.
func get_letter() -> int:
	var phrase := get_phrase()
	return int(lerpf(_letters[phrase], _get_end(phrase), get_phrase_progress()))


## Última frase que começa até a letra.
func find_phrase(letter: int) -> int:
	var phrase := 0
	while phrase + 1 < _letters.size() and _letters[phrase + 1] <= letter:
		phrase += 1
	return phrase


static func get_reading_time(read_text: String) -> float:
	return READING_BASE + read_text.length() * READING_PER_LETTER


## Letra em que começa cada frase: depois de um ponto seguido de espaço, ou de uma quebra de linha.
static func split(full_text: String) -> Array[int]:
	var starts: Array[int] = []
	var is_start := true
	for index in full_text.length():
		var letter := full_text[index]
		var is_blank := letter.strip_edges().is_empty()
		if is_start and not is_blank:
			starts.append(index)
			is_start = false
		elif is_blank and not is_start:
			is_start = letter == "\n" or _ends_phrase(full_text, index - 1)
	return starts if not starts.is_empty() else [0]


## Verdadeiro se há um ponto final na letra ou antes das aspas que terminam nela.
static func _ends_phrase(full_text: String, index: int) -> bool:
	while index > 0 and full_text[index] in _CLOSERS:
		index -= 1
	return full_text[index] in _ENDINGS


func _get_end(phrase: int) -> int:
	return _letters[phrase + 1] if phrase + 1 < _letters.size() else text.length()
