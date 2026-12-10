class_name GameEvent
extends RefCounted
## Algo que aconteceu (fato) ou que alguém quer que aconteça (pedido).
##
## Os dados são sempre simples, como definido em `PlainData`. Assim um evento pode ser
## comparado com o conteúdo de uma campanha, gravado ou enviado para fora.

# Fatos.
const ADVENTURE_STARTED := "adventure_started"
const ADVENTURE_RESUMED := "adventure_resumed"
const MAP_ENTERED := "map_entered"
const REGION_ENTERED := "region_entered"
const OBJECT_USED := "object_used"
const OBJECT_REFUSED := "object_refused"
const OBJECT_STATE_CHANGED := "object_state_changed"
const REWARD_GRANTED := "reward_granted"
const DIALOGUE_STARTED := "dialogue_started"
const DIALOGUE_OPTION_CHOSEN := "dialogue_option_chosen"
const DIALOGUE_ENDED := "dialogue_ended"
const FLAG_CHANGED := "flag_changed"
const DECISION_MADE := "decision_made"
const QUEST_AVAILABLE := "quest_available"
const QUEST_STARTED := "quest_started"
## O grupo escolheu no diário a missão que o acompanhamento mostra.
const QUEST_TRACKED := "quest_tracked"
const OBJECTIVE_REVEALED := "objective_revealed"
const OBJECTIVE_COMPLETED := "objective_completed"
const QUEST_COMPLETED := "quest_completed"
const QUEST_FAILED := "quest_failed"
const JOURNAL_ENTRY_ADDED := "journal_entry_added"
const CAMPAIGN_ENDED := "campaign_ended"
const NARRATION_STARTED := "narration_started"
const NARRATION_ENDED := "narration_ended"
const MOOD_CHANGED := "mood_changed"
const SETTING_CHANGED := "setting_changed"
const PERIOD_CHANGED := "period_changed"
const SOUNDSCAPE_CHANGED := "soundscape_changed"
const DICE_ROLLED := "dice_rolled"
const CHECK_RESOLVED := "check_resolved"
const CAMP_STARTED := "camp_started"
const CAMP_ENDED := "camp_ended"
const REST_STARTED := "rest_started"
const NIGHT_DISTURBED := "night_disturbed"
const HEROES_RESTED := "heroes_rested"
const PARTY_DAMAGED := "party_damaged"
const REST_ADVISED := "rest_advised"
const ITEM_GIVEN := "item_given"
const ITEM_USED := "item_used"
const ITEM_DISCARDED := "item_discarded"
const ITEM_BOUGHT := "item_bought"
const ITEM_SOLD := "item_sold"
const EQUIPMENT_CHANGED := "equipment_changed"
const SPELL_CAST := "spell_cast"
const TALENT_USED := "talent_used"
const LEVEL_GAINED := "level_gained"
const ENCOUNTER_RESOLVED := "encounter_resolved"
const CHECKPOINT_RESTORED := "checkpoint_restored"
const BATTLE_STARTED := "battle_started"
const BATTLE_TURN_STARTED := "battle_turn_started"
const BATTLE_ATTACKED := "battle_attacked"
const BATTLE_DAMAGED := "battle_damaged"
const BATTLE_HEALED := "battle_healed"
const BATTLE_CAST := "battle_cast"
const BATTLE_TALENT_USED := "battle_talent_used"
const BATTLE_FALLEN := "battle_fallen"
const BATTLE_ENDED := "battle_ended"
const BATTLE_MOMENT := "battle_moment"
const JOURNEY_STARTED := "journey_started"
const ROAD_EVENT_HAPPENED := "road_event_happened"

# Pedidos. O nome sempre termina em `_requested`.
const EXIT_REQUESTED := "exit_requested"
const TRAVEL_REQUESTED := "travel_requested"
const REGION_MAP_REQUESTED := "region_map_requested"
const DIALOGUE_REQUESTED := "dialogue_requested"
const READING_REQUESTED := "reading_requested"
const NARRATION_REQUESTED := "narration_requested"
const JOURNAL_REQUESTED := "journal_requested"
const ENCOUNTER_REQUESTED := "encounter_requested"
const REST_REQUESTED := "rest_requested"
const CAMP_REQUESTED := "camp_requested"
const INN_REQUESTED := "inn_requested"
const CHECK_REQUESTED := "check_requested"
const INVENTORY_REQUESTED := "inventory_requested"
const SHOP_REQUESTED := "shop_requested"
const GRIMOIRE_REQUESTED := "grimoire_requested"
const GROWTH_REQUESTED := "growth_requested"
const SAVE_REQUESTED := "save_requested"
const SOUND_REQUESTED := "sound_requested"

## Todos os tipos de evento e os dados obrigatórios de cada um. `player` é a posição da
## vaga do jogador, começando em 0.
const SCHEMA: Dictionary[String, Dictionary] = {
	ADVENTURE_STARTED: {"campaign": TYPE_STRING},
	# Uma aventura gravada continua. Não é uma chegada: nada do começo nem do mapa se repete.
	ADVENTURE_RESUMED: {"campaign": TYPE_STRING, "map": TYPE_STRING},
	MAP_ENTERED: {"map": TYPE_STRING, "entry": TYPE_STRING},
	REGION_ENTERED: {"region": TYPE_STRING, "map": TYPE_STRING, "player": TYPE_INT},
	OBJECT_USED: {
		"object": TYPE_STRING, "kind": TYPE_STRING, "map": TYPE_STRING, "player": TYPE_INT
	},
	OBJECT_REFUSED: {
		"object": TYPE_STRING, "kind": TYPE_STRING, "map": TYPE_STRING, "player": TYPE_INT
	},
	OBJECT_STATE_CHANGED: {"object": TYPE_STRING, "state": TYPE_STRING, "map": TYPE_STRING},
	REWARD_GRANTED: {
		"source": TYPE_STRING, "text": TYPE_STRING, "gold": TYPE_INT, "experience": TYPE_INT,
		"items": TYPE_ARRAY,
	},
	DIALOGUE_STARTED: {"dialogue": TYPE_STRING, "npc": TYPE_STRING, "player": TYPE_INT},
	DIALOGUE_OPTION_CHOSEN: {"dialogue": TYPE_STRING, "text": TYPE_STRING, "player": TYPE_INT},
	DIALOGUE_ENDED: {"dialogue": TYPE_STRING, "npc": TYPE_STRING, "player": TYPE_INT},
	FLAG_CHANGED: {"flag": TYPE_STRING, "value": TYPE_BOOL},
	DECISION_MADE: {"decision": TYPE_STRING, "choice": TYPE_STRING},
	QUEST_AVAILABLE: {"quest": TYPE_STRING},
	QUEST_STARTED: {"quest": TYPE_STRING},
	QUEST_TRACKED: {"quest": TYPE_STRING},
	OBJECTIVE_REVEALED: {"quest": TYPE_STRING, "objective": TYPE_STRING},
	OBJECTIVE_COMPLETED: {"quest": TYPE_STRING, "objective": TYPE_STRING},
	QUEST_COMPLETED: {"quest": TYPE_STRING},
	QUEST_FAILED: {"quest": TYPE_STRING},
	JOURNAL_ENTRY_ADDED: {"text": TYPE_STRING},
	# A campanha chegou a um fim, o da narração. O grupo ainda pode explorar.
	CAMPAIGN_ENDED: {"campaign": TYPE_STRING, "narration": TYPE_STRING},
	# O texto que está na tela, para quem for ler em voz alta. `narration` é vazio se ele não vier
	# de uma narração da campanha.
	NARRATION_STARTED: {"narration": TYPE_STRING, "title": TYPE_STRING, "text": TYPE_STRING},
	NARRATION_ENDED: {"narration": TYPE_STRING},
	# O clima da cena, entre os `CampaignSchema.MOODS`.
	MOOD_CHANGED: {"mood": TYPE_STRING},
	# O ambiente da cena. `from` é vazio no começo, e os dois são dos `CampaignSchema.SETTINGS`, `camp`
	# ou `battle`.
	SETTING_CHANGED: {"from": TYPE_STRING, "to": TYPE_STRING},
	# Parte do dia, entre os `CampaignSchema.PERIODS`. Quando várias passam de uma vez, como em uma
	# noite de sono, só a última é contada.
	PERIOD_CHANGED: {"period": TYPE_STRING, "day": TYPE_INT},
	# Tudo o que decide a música e o som do lugar. `place` é o lugar que se ouve, que em uma luta
	# continua o do mapa. `music` e `ambience` são o que a campanha ou o mestre pediu, `silence`, ou
	# vazio para o jogo escolher. `transition` é uma das `AudioSchema.TRANSITIONS`.
	SOUNDSCAPE_CHANGED: {
		"setting": TYPE_STRING, "place": TYPE_STRING, "mood": TYPE_STRING, "period": TYPE_STRING,
		"music": TYPE_STRING, "ambience": TYPE_STRING, "transition": TYPE_STRING,
	},
	# `player` é -1 se ninguém comanda o personagem. `kept` e `rerolled` são posições em `dice`.
	DICE_ROLLED: {
		"request": TYPE_STRING, "character": TYPE_STRING, "player": TYPE_INT,
		"purpose": TYPE_STRING, "expression": TYPE_STRING, "dice": TYPE_ARRAY,
		"kept": TYPE_ARRAY, "rerolled": TYPE_INT, "modifier": TYPE_INT, "total": TYPE_INT,
	},
	# `player` é quem rolou, ou -1 em um teste em grupo. `results` traz a conta de cada um, como em
	# `D20Result`.
	CHECK_RESOLVED: {
		"check": TYPE_STRING, "passed": TYPE_BOOL, "player": TYPE_INT, "results": TYPE_ARRAY
	},
	# O que muda de mãos fora das lutas. `player` e `to` são vagas, ou -1 para a bolsa do grupo, e
	# `price` está em peças de cobre.
	ITEM_GIVEN: {"item": TYPE_STRING, "count": TYPE_INT, "player": TYPE_INT, "to": TYPE_INT},
	ITEM_USED: {
		"item": TYPE_STRING, "player": TYPE_INT, "to": TYPE_INT, "results": TYPE_ARRAY
	},
	ITEM_DISCARDED: {"item": TYPE_STRING, "count": TYPE_INT, "player": TYPE_INT},
	ITEM_BOUGHT: {
		"shop": TYPE_STRING, "item": TYPE_STRING, "count": TYPE_INT, "price": TYPE_INT,
		"player": TYPE_INT,
	},
	ITEM_SOLD: {
		"shop": TYPE_STRING, "item": TYPE_STRING, "count": TYPE_INT, "price": TYPE_INT,
		"player": TYPE_INT,
	},
	EQUIPMENT_CHANGED: {"item": TYPE_STRING, "player": TYPE_INT},
	# Magias e talentos usados fora das lutas. `slot` é 0 em um truque ou ritual, e `object`, vazio se
	# ela não foi em um objeto. `results` tem `player` e `amount` de cada um que ela ajudou.
	SPELL_CAST: {
		"spell": TYPE_STRING, "player": TYPE_INT, "slot": TYPE_INT, "object": TYPE_STRING,
		"results": TYPE_ARRAY,
	},
	TALENT_USED: {"talent": TYPE_STRING, "player": TYPE_INT, "results": TYPE_ARRAY},
	LEVEL_GAINED: {"player": TYPE_INT, "name": TYPE_STRING, "level": TYPE_INT},
	# O grupo montou ou levantou um acampamento.
	CAMP_STARTED: {"camp": TYPE_STRING},
	CAMP_ENDED: {"camp": TYPE_STRING},
	# Todos aceitaram o descanso. `source` é o acampamento ou a hospedagem.
	REST_STARTED: {"kind": TYPE_STRING, "source": TYPE_STRING},
	# Algo aconteceu durante a noite. Se `interrupts`, o descanso não valeu.
	NIGHT_DISTURBED: {"source": TYPE_STRING, "night": TYPE_STRING, "interrupts": TYPE_BOOL},
	# O mestre lembra que o grupo pode descansar por perto. `name` é o lugar, e `kind`, o descanso.
	REST_ADVISED: {"name": TYPE_STRING, "kind": TYPE_STRING},
	# `kind` é um dos de `Hero.RESTS`, e `healed`, uma lista com `name`, `player`, `amount`, `food`,
	# o que a pessoa comeu, e `has_power`, se recuperou magias ou talentos. Vazia, ninguém precisava
	# descansar, e o descanso ficou para depois.
	HEROES_RESTED: {"kind": TYPE_STRING, "source": TYPE_STRING, "healed": TYPE_ARRAY},
	PARTY_DAMAGED: {"source": TYPE_STRING, "results": TYPE_ARRAY},
	# `outcome` é um dos de `CampaignSchema.ENCOUNTER_OUTCOMES`.
	ENCOUNTER_RESOLVED: {"encounter": TYPE_STRING, "outcome": TYPE_STRING},
	# A história voltou para antes de um encontro: o que se sabia dela precisa ser lido de novo.
	CHECKPOINT_RESTORED: {"encounter": TYPE_STRING},
	# Uma luta, no momento em que cada coisa aparece na tela, para quem for tocar sons ou narrar. Os
	# participantes são chamados pelo nome, e `player` é -1 nos inimigos.
	BATTLE_STARTED: {"encounter": TYPE_STRING, "enemies": TYPE_ARRAY},
	BATTLE_TURN_STARTED: {"name": TYPE_STRING, "player": TYPE_INT, "round": TYPE_INT},
	BATTLE_ATTACKED: {
		"name": TYPE_STRING, "target": TYPE_STRING, "attack": TYPE_STRING, "is_ranged": TYPE_BOOL,
		"hits": TYPE_BOOL, "is_critical": TYPE_BOOL,
	},
	BATTLE_DAMAGED: {"name": TYPE_STRING, "amount": TYPE_INT, "types": TYPE_ARRAY},
	BATTLE_HEALED: {"name": TYPE_STRING, "amount": TYPE_INT},
	BATTLE_CAST: {"name": TYPE_STRING, "player": TYPE_INT, "spell": TYPE_STRING},
	BATTLE_TALENT_USED: {"name": TYPE_STRING, "player": TYPE_INT, "talent": TYPE_STRING},
	BATTLE_FALLEN: {"name": TYPE_STRING, "player": TYPE_INT, "is_dead": TYPE_BOOL},
	# `outcome` é um dos de `Battle`: `victory`, `defeat` ou `retreat`.
	BATTLE_ENDED: {"encounter": TYPE_STRING, "outcome": TYPE_STRING, "rounds": TYPE_INT},
	# Um fato da luta que ensina uma regra, para as dicas: `what` é o nome do fato em `Battle`,
	# `player` e `target_player` são vagas ou -1, e `detail`, o que o fato tem de especial, como
	# `critical`, `cover`, a ação, a magia ou o item.
	BATTLE_MOMENT: {
		"what": TYPE_STRING, "player": TYPE_INT, "target_player": TYPE_INT, "detail": TYPE_STRING
	},
	# O grupo parte pelo mapa da região, de um lugar para outro.
	JOURNEY_STARTED: {"from": TYPE_STRING, "to": TYPE_STRING, "hours": TYPE_INT},
	ROAD_EVENT_HAPPENED: {"road": TYPE_STRING, "road_event": TYPE_STRING},
	EXIT_REQUESTED: {"object": TYPE_STRING, "player": TYPE_INT},
	# O grupo quer abrir o mapa da região.
	REGION_MAP_REQUESTED: {"player": TYPE_INT},
	TRAVEL_REQUESTED: {"map": TYPE_STRING, "entry": TYPE_STRING},
	DIALOGUE_REQUESTED: {"dialogue": TYPE_STRING, "npc": TYPE_STRING, "player": TYPE_INT},
	READING_REQUESTED: {
		"title": TYPE_STRING, "pages": TYPE_ARRAY, "kind": TYPE_STRING, "player": TYPE_INT
	},
	# `voice` tem os campos de `NarrationSchema.VOICE`. Como a narração aparece, se for uma da campanha,
	# está na definição dela.
	NARRATION_REQUESTED: {
		"narration": TYPE_STRING, "title": TYPE_STRING, "text": TYPE_STRING, "wait": TYPE_BOOL,
		"voice": TYPE_DICTIONARY,
	},
	JOURNAL_REQUESTED: {},
	ENCOUNTER_REQUESTED: {"encounter": TYPE_STRING, "map": TYPE_STRING, "spot": TYPE_STRING},
	REST_REQUESTED: {"object": TYPE_STRING, "player": TYPE_INT},
	# O grupo quer acampar em volta de uma fogueira que o permite.
	CAMP_REQUESTED: {"camp": TYPE_STRING, "player": TYPE_INT},
	INN_REQUESTED: {"inn": TYPE_STRING, "player": TYPE_INT},
	# `player` é quem provocou o teste, ou -1 se foi o mestre. `object` é o objeto usado, ou vazio.
	CHECK_REQUESTED: {"check": TYPE_STRING, "object": TYPE_STRING, "player": TYPE_INT},
	INVENTORY_REQUESTED: {"player": TYPE_INT},
	SHOP_REQUESTED: {"shop": TYPE_STRING, "player": TYPE_INT},
	GRIMOIRE_REQUESTED: {"player": TYPE_INT},
	# Alguém do grupo tem um nível esperando.
	GROWTH_REQUESTED: {},
	# O mestre quer guardar este momento. A gravação espera o grupo ficar livre.
	SAVE_REQUESTED: {},
	# A campanha ou o mestre quer um som de `data/audio/sounds`.
	SOUND_REQUESTED: {"sound": TYPE_STRING},
}

## Chave que indica o tipo do evento em um padrão de `matches`.
const _PATTERN_TYPE_KEY := "event"

var type: String
## Somente leitura, porque o mesmo evento é entregue a todos.
var data: Dictionary


func _init(event_type: String, event_data: Dictionary) -> void:
	type = event_type
	data = PlainData.copy_read_only(event_data)


## Verdadeiro se é algo que alguém quer, e não algo que já aconteceu.
func is_request() -> bool:
	return type.ends_with("_requested")


## Explica por que tipo e dados não formam um evento, ou retorna vazio se formarem.
static func find_problem(event_type: String, event_data: Dictionary) -> String:
	if not SCHEMA.has(event_type):
		return "tipo desconhecido"
	var fields := SCHEMA[event_type]
	for field: String in fields:
		if not event_data.has(field):
			return "falta o dado '%s'" % field
		if typeof(event_data[field]) != fields[field]:
			return "o dado '%s' deveria ser %s" % [field, type_string(fields[field])]
	for field: Variant in event_data:
		if not fields.has(field):
			return "dado desconhecido '%s'" % field
		if not PlainData.is_plain(event_data[field]):
			return "o dado '%s' contém algo que não é um valor simples" % field
	return ""


## Verdadeiro se o evento tem o tipo em `event` e todos os outros valores do padrão, como
## `{"event": "map_entered", "map": "forest"}`. Dados fora do padrão são ignorados.
func matches(pattern: Dictionary) -> bool:
	if pattern.get(_PATTERN_TYPE_KEY) != type:
		return false
	for key: String in pattern:
		if key != _PATTERN_TYPE_KEY and (not data.has(key) or data[key] != pattern[key]):
			return false
	return true
