class_name TimeTexts
## Textos sobre a hora da aventura.

const PERIOD_NAMES: Dictionary[String, String] = {
	Clock.MORNING: "manhã", Clock.AFTERNOON: "tarde", Clock.DUSK: "entardecer", Clock.NIGHT: "noite",
}


## Dia e hora, como "Dia 2, noite, 21h05".
static func get_moment(clock: Clock) -> String:
	return "Dia %d, %s, %s" % [
		clock.get_day(), PERIOD_NAMES[clock.get_period()], get_hour(clock.get_time_of_day())
	]


## Lugar em que o grupo está e, se a campanha contar o tempo, a hora.
static func get_place(story: Story) -> String:
	var place := "" if story.current_map.is_empty() else str(story.campaign.maps[story.current_map].name)
	return place if story.campaign.clock == null else "%s\n%s" % [place, get_moment(story.clock)]


## Hora do dia, como "8h" ou "21h05", em minutos desde a meia-noite.
static func get_hour(minute: int) -> String:
	@warning_ignore("integer_division")
	var hour := minute / Clock.HOUR
	var rest := minute % Clock.HOUR
	return "%dh" % hour if rest == 0 else "%dh%02d" % [hour, rest]


## Duração, como "1 hora" ou "9 horas e 30 minutos".
static func get_duration(minutes: int) -> String:
	@warning_ignore("integer_division")
	var hours := minutes / Clock.HOUR
	var rest := minutes % Clock.HOUR
	var parts := PackedStringArray()
	if hours > 0:
		parts.append("%d %s" % [hours, "hora" if hours == 1 else "horas"])
	if rest > 0 or hours == 0:
		parts.append("%d %s" % [rest, "minuto" if rest == 1 else "minutos"])
	return " e ".join(parts)
