class_name BattleTexts
## Frases de uma luta: o registro, as descrições das ações e o que esperar de um ataque.

## Cor dos inimigos, que não é a de nenhum jogador.
const ENEMY_COLOR := Color("a45ccb")

const ACTION_TEXTS: Dictionary[String, String] = {
	"dodge": "Até o seu próximo turno, quem atacar você tem desvantagem.",
	"dash": "Soma o seu deslocamento de novo neste turno.",
	"disengage": "Neste turno, sair de perto dos inimigos não provoca ataques.",
	"help": "O próximo ataque de um companheiro contra o inimigo tem vantagem.",
	"hide": "Atrás de uma boa cobertura, os inimigos perdem você de vista.",
	"search": "Procura inimigos escondidos.",
	"ready": "Espera: ataca com a reação o primeiro inimigo que chegar ao alcance.",
	"stabilize": "Medicina, dificuldade 10: o companheiro deixa de correr risco.",
}
const COVER_NAMES: Array[String] = [
	"", "Meia cobertura", "Três quartos de cobertura", "Cobertura total"
]

const _VERBS: Dictionary[String, String] = {
	"dodge": "se esquiva", "dash": "dispara", "disengage": "recua com cuidado",
	"hide": "procura um esconderijo", "search": "procura quem se esconde",
	"ready": "prepara um ataque", "help": "ajuda contra %s", "stabilize": "socorre %s",
}


## Linha do registro para um fato da luta, ou vazio se ele não precisar de uma.
static func describe(battle: Battle, fact: Dictionary) -> String:
	var name := _get_name(battle, fact.get("combatant", ""))
	match fact.what:
		"ambushed":
			if fact.surprised.is_empty():
				return "Uma emboscada! O grupo percebeu a tempo."
			return "Emboscada! Surpresa para %s." % join(fact.surprised.map(
				func(id: String) -> String: return _get_name(battle, id)
			))
		"round_started":
			return "Rodada %d" % fact.round
		"turn_skipped":
			return "%s %s e perde o turno." % [
				name, "está sem reação" if fact.is_surprised else "não consegue agir"
			]
		"attacked":
			return _describe_attack(battle, fact)
		"damaged":
			return _describe_damage(name, fact)
		"healed":
			return "%s recupera %s%s." % [
				name, count_points(fact.amount), " e acorda" if fact.woke_up else ""
			]
		"fell":
			return "%s cai inconsciente!" % name
		"died":
			return "%s %s." % [name, "morre" if battle.find(fact.combatant).is_hero() else "é derrotado"]
		"death_save_rolled":
			return "%s resiste à morte: %d. %s" % [name, fact.roll.total, count_death_saves(fact)]
		"death_save_changed":
			return "%s piora. %s" % [name, count_death_saves(fact)]
		"stabilized":
			return "%s está fora de perigo." % name
		"saved":
			return "%s %s a %s." % [name, "resiste" if fact.passed else "não resiste", fact.cause]
		"checked":
			return "%s, %s: %d. %s" % [
				name, Skills.NAMES[fact.skill], fact.roll.total, "Conseguiu." if fact.passed else "Falhou."
			]
		"condition_added":
			return "%s: %s." % [name, Conditions.NAMES[fact.condition]]
		"acted":
			if _VERBS.has(fact.action):
				var verb := _VERBS[fact.action]
				if "%s" in verb:
					verb = verb % _get_name(battle, fact.target)
				return "%s %s." % [name, verb]
		"revealed":
			return "%s aparece." % name
		"left":
			return "%s foge." % name
		"feature_used":
			return "%s usa o cenário: %s." % [name, fact.name]
		"reinforcements_arrived":
			return "Chegam mais inimigos!"
	return ""


## O que esperar de um ataque, em linhas curtas. `preview` vem de `BattleAttacks.preview`.
static func describe_preview(strike: Strike, preview: Dictionary) -> String:
	if not preview.problem.is_empty():
		return preview.problem
	var lines := PackedStringArray()
	lines.append("%d%% de acerto contra CA %d · Dano %s" % [
		roundi(preview.chance * 100.0), preview.armor_class, preview.damage
	])
	var reasons := PackedStringArray()
	if preview.cover != BattleGrid.Cover.NONE:
		reasons.append(COVER_NAMES[preview.cover])
	if not preview.advantages.is_empty():
		reasons.append("Vantagem: %s" % ", ".join(PackedStringArray(preview.advantages)))
	if not preview.disadvantages.is_empty():
		reasons.append("Desvantagem: %s" % ", ".join(PackedStringArray(preview.disadvantages)))
	if reasons.is_empty():
		reasons.append("Alcance %s" % strike.get_range_text())
	lines.append(" · ".join(reasons))
	return "\n".join(lines)


## Alcance e dano de um ataque, antes de escolher o alvo.
static func describe_strike(strike: Strike) -> String:
	var attack := strike.create_attack()
	return "Ataque %s · Dano %s\nAlcance %s" % [
		CheckTexts.get_signed(attack.test.get_total_modifier()).replace(" ", ""),
		attack.get_damage_text(), strike.get_range_text(),
	]


static func count_points(amount: int) -> String:
	return "1 ponto de vida" if amount == 1 else "%d pontos de vida" % amount


static func count_death_saves(fact: Dictionary) -> String:
	return "Sucessos: %d de 3. Falhas: %d de 3." % [fact.successes, fact.failures]


## Nomes em sequência, como "Bia, Caio e Davi".
static func join(names: Array) -> String:
	if names.size() < 2:
		return "".join(PackedStringArray(names))
	return "%s e %s" % [", ".join(PackedStringArray(names.slice(0, -1))), names[-1]]


static func _describe_attack(battle: Battle, fact: Dictionary) -> String:
	var result := "erra"
	if fact.is_critical:
		result = "acerta em cheio"
	elif fact.hits:
		result = "acerta"
	return "%s%s %s %s com %s." % [
		_get_name(battle, fact.combatant), " reage e" if fact.is_reaction else "", result,
		_get_name(battle, fact.target), lower_first(fact.strike),
	]


static func _describe_damage(name: String, fact: Dictionary) -> String:
	if fact.amount == 0:
		return "%s não sofre dano." % name
	var note := ""
	if fact.amount < fact.rolled:
		note = ", com resistência"
	elif fact.amount > fact.rolled:
		note = ", por vulnerabilidade"
	return "%s perde %s%s." % [name, count_points(fact.amount), note]


static func lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


static func _get_name(battle: Battle, id: String) -> String:
	var combatant := battle.find(id)
	return "" if combatant == null else combatant.name
