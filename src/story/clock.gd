class_name Clock
extends RefCounted
## Relógio da aventura: os minutos desde a meia-noite do primeiro dia.
##
## Existe em toda campanha, porque os descansos dependem dele. Só uma com `clock` deixa o tempo passar
## enquanto o grupo explora e mostra a hora.

const HOUR := 60
const DAY := 24 * HOUR
## Hora em que a noite acaba, em minutos.
const DAWN := 6 * HOUR
const MORNING := "morning"
const AFTERNOON := "afternoon"
const DUSK := "dusk"
const NIGHT := "night"

## Hora em que cada período começa. Antes do primeiro, ainda é noite.
const _STARTS: Dictionary[String, int] = {MORNING: 6, AFTERNOON: 12, DUSK: 17, NIGHT: 20}

var now := 0


func advance(minutes: int) -> void:
	now += maxi(minutes, 0)


## Dia da aventura, a partir de 1.
func get_day() -> int:
	@warning_ignore("integer_division")
	return now / DAY + 1


## Minutos desde a meia-noite.
func get_time_of_day() -> int:
	return now % DAY


## Um dos `CampaignSchema.PERIODS`.
func get_period() -> String:
	return get_period_at(now)


static func get_period_at(minute: int) -> String:
	var period := NIGHT
	for candidate in _STARTS:
		if minute % DAY >= _STARTS[candidate] * HOUR:
			period = candidate
	return period


## Minutos que faltam para o próximo período.
func get_minutes_to_next() -> int:
	for period in _STARTS:
		if _STARTS[period] * HOUR > get_time_of_day():
			return _STARTS[period] * HOUR - get_time_of_day()
	return DAY - get_time_of_day() + _STARTS[MORNING] * HOUR


func to_dict() -> Dictionary:
	return {"now": now}


func load_dict(data: Dictionary) -> void:
	now = data.now
