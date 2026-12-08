class_name MasterDesk
extends RefCounted
## Mesa do mestre: o que ele pode saber e fazer.
##
## O mestre não altera o jogo. Ele pede, e a mesa confere o pedido com as regras da campanha antes
## de entregá-lo à `Story`. Decisões, objetivos concluídos e recompensas nunca são dele: pertencem
## aos jogadores e ao que a campanha escreveu.

## Efeitos que o mestre pode pedir por conta própria, além dos escritos nas narrações.
const ALLOWED_EFFECTS: Array[String] = [
	"narrate", "journal", "set_flag", "clear_flag", "start_quest", "reveal_objective",
	"set_object", "mood", "travel", "check", "start_encounter", "allow_rest", "music", "ambience",
	"sound",
]

## Definição da campanha, somente leitura.
var campaign: Campaign:
	get:
		return _story.campaign

var _story: Story


func _init(story: Story) -> void:
	_story = story


## Retrato da partida em dados simples, que pode ser gravado ou enviado para fora.
func get_snapshot() -> Dictionary:
	return _story.get_snapshot()


## Verdadeiro se todas as condições forem verdade. Ninguém age, então condições sobre um
## personagem são falsas.
func is_met(conditions: Array) -> bool:
	return _story.is_met(conditions)


func has_told(narration_id: String) -> bool:
	return _story.has_told(narration_id)


## Conta uma narração da campanha, com os efeitos dela. Retorna `false`, sem fazer nada, se ela não
## existir, já tiver sido contada ou ainda não for a hora.
func tell(narration_id: String) -> bool:
	return campaign.narrations.has(narration_id) and _story.tell(narration_id)


## Pede um encontro da campanha. Retorna `false` se ele não existir, já tiver sido superado ou ainda
## não for a hora. Quem luta são os jogadores: o mestre não decide o resultado.
func request_encounter(encounter_id: String) -> bool:
	return campaign.encounters.has(encounter_id) and _story.request_encounter(encounter_id)


## Pede um teste da campanha. Quem rola são os jogadores, e as consequências são as que a campanha
## escreveu: o mestre não tem como escolher o resultado. Retorna `false` se o teste não existir ou
## se ninguém puder tentar agora.
func request_check(check_id: String) -> bool:
	return campaign.checks.has(check_id) and _story.request_check(check_id)


## Explica por que o grupo não pode fazer esse descanso agora, ou retorna vazio. `kind` é um dos
## `Hero.RESTS`. O lugar ainda pode recusar.
func find_rest_problem(kind: String) -> String:
	return _story.resting.find_limit(kind) if kind in Hero.RESTS else "Esse descanso não existe."


## Lembra o grupo cansado de que dá para descansar neste mapa. Retorna `false` se ninguém precisar ou se
## não houver onde.
func advise_rest() -> bool:
	return _story.resting.advise()


## Libera um descanso além dos limites, no máximo um por dia. Retorna `false` se já liberou hoje.
func allow_rest(kind: String) -> bool:
	return _story.resting.allow(kind)


## O que pode acontecer na noite que está começando. Só há algo em resposta a `rest_started`.
func list_nights() -> Array[String]:
	return _story.resting.list_nights()


## Escolhe o que acontece na noite que está começando, entre o que a campanha escreveu para o lugar. Só
## vale em resposta a `rest_started`. Retorna `false` se isso não puder acontecer.
func request_night(night_id: String) -> bool:
	return _story.resting.ask_night(night_id)


## Pede para guardar este momento. A gravação acontece assim que o grupo estiver livre.
func request_save() -> void:
	GameEvents.publish(GameEvent.SAVE_REQUESTED)


## Aplica efeitos criados pelo mestre, no mesmo formato das campanhas. Com qualquer problema, nada é
## aplicado, e a lista do que corrigir é retornada.
func act(effects: Array) -> Array[String]:
	var reader := CampaignReader.new()
	var type := {"list_of": CampaignSchema.Type.EFFECT}
	var ready_effects: Variant = reader.read(effects, type, "mestre")
	if not reader.problems.is_empty():
		return reader.problems
	var problems := campaign.find_effect_problems(ready_effects)
	for effect: Dictionary in ready_effects:
		if not ALLOWED_EFFECTS.any(func(kind: String) -> bool: return effect.has(kind)):
			problems.append("mestre: '%s' não cabe ao mestre." % effect.keys()[0])
		var check_id := _find_check_with(effect)
		if not check_id.is_empty():
			problems.append("mestre: isso depende do teste '%s'." % check_id)
		var encounter_id := _find_encounter_with(effect)
		if not encounter_id.is_empty():
			problems.append("mestre: isso depende do encontro '%s'." % encounter_id)
	if problems.is_empty():
		_story.apply(ready_effects)
	return problems


## Teste que tem o efeito entre as consequências, ou vazio. Se o mestre pudesse provocá-la por conta
## própria, o dado não valeria nada.
func _find_check_with(effect: Dictionary) -> String:
	for check_id: String in campaign.checks:
		var check: Dictionary = campaign.checks[check_id]
		if effect in check.on_success or effect in check.on_failure:
			return check_id
	return ""


## Encontro que tem o efeito entre as consequências, ou vazio, pelo mesmo motivo.
func _find_encounter_with(effect: Dictionary) -> String:
	for encounter_id: String in campaign.encounters:
		var encounter: Dictionary = campaign.encounters[encounter_id]
		if effect in encounter.on_victory + encounter.on_retreat + encounter.on_avoid:
			return encounter_id
	return ""
