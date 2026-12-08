class_name SpellLife
## Até quando dura cada magia. O jogo não conta as horas: cada duração acaba em um momento que todos
## veem.

enum Moment { BATTLE_END, MAP_CHANGE, SHORT_REST, LONG_REST }

## Duração mais longa que acaba em cada momento.
const _LIMITS: Dictionary[Moment, String] = {
	Moment.BATTLE_END: SpellSchema.TEN_MINUTES,
	Moment.MAP_CHANGE: SpellSchema.TEN_MINUTES,
	Moment.SHORT_REST: SpellSchema.HOUR,
	Moment.LONG_REST: SpellSchema.EIGHT_HOURS,
}
const _ROUNDS: Dictionary[String, int] = {SpellSchema.ROUND: 1, SpellSchema.MINUTE: 10}
const NAMES: Dictionary[String, String] = {
	SpellSchema.INSTANT: "Imediata",
	SpellSchema.ROUND: "1 rodada",
	SpellSchema.MINUTE: "10 rodadas",
	SpellSchema.TEN_MINUTES: "Até o fim da luta ou sair do mapa",
	SpellSchema.HOUR: "Até o próximo descanso",
	SpellSchema.EIGHT_HOURS: "Até o descanso longo",
}


static func ends_at(duration: String, moment: Moment) -> bool:
	return (
		SpellSchema.DURATIONS.find(duration) <= SpellSchema.DURATIONS.find(_LIMITS[moment])
	)


## Rodadas que dura na luta, ou 0 se durar mais que ela.
static func get_rounds(duration: String) -> int:
	return _ROUNDS.get(duration, 0)


## Encerra os bônus que não passam desse momento. Retorna quantos acabaram.
static func expire(boons: Boons, moment: Moment) -> int:
	var count := 0
	for key: String in boons.get_all().keys():
		var duration: String = boons.get_all()[key].origin.get("duration", SpellSchema.ROUND)
		if ends_at(duration, moment):
			count += int(boons.remove(key))
	return count
