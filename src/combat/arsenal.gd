class_name Arsenal
## Armas de um herói durante a luta: com que ele pode atacar, o que precisa sacar e o que se gasta.
##
## Trocar de arma, ou pegar na mochila algo para arremessar, usa a interação livre do turno.

const _NO_INTERACTION := "Já trocou de arma neste turno."


## Ataques possíveis com o que está nas mãos e na mochila, primeiro os das mãos. O golpe desarmado só
## aparece para quem não tem outro de perto.
static func list_strikes(actor: Combatant) -> Array[Strike]:
	var equipment := actor.sheet.equipment
	var held := equipment.get_item(Equipment.MAIN_HAND)
	var other := equipment.get_item(Equipment.OFF_HAND)
	var strikes: Array[Strike] = []
	var known: Dictionary[String, bool] = {}
	if held != null:
		known[held.id] = true
		strikes.append_array(_create_strikes(actor, held, true))
	if other != null and not other.weapon.is_empty():
		strikes.append_array(_create_off_hand_strikes(actor, other))
	for stack in actor.pack.get_stacks():
		var item := ItemCatalog.find(stack.item)
		if not item.weapon.is_empty() and not known.has(item.id):
			known[item.id] = true
			strikes.append_array(_create_strikes(actor, item, false))
	if strikes.all(func(strike: Strike) -> bool: return strike.is_ranged or strike.is_off_hand):
		strikes.append(create_unarmed(actor))
	return strikes


## Ataque de perto com o que já está na mão, para reagir.
static func get_ready_strike(actor: Combatant) -> Strike:
	for strike in list_strikes(actor):
		if not strike.is_ranged and not strike.needs_draw:
			return strike
	return create_unarmed(actor)


static func create_unarmed(actor: Combatant) -> Strike:
	return Strike.from_weapon(actor.sheet, Weapons.UNARMED)


## Explica por que falta algo para o ataque, ou retorna vazio. Não olha o que ele custa no turno.
static func find_problem(actor: Combatant, strike: Strike) -> String:
	if actor.pack == null or strike.weapon.is_empty() or strike.weapon == Weapons.UNARMED:
		return ""
	if not _has(actor, strike):
		return "Não tem mais essa arma."
	if not strike.ammunition.is_empty() and not actor.pack.has(strike.ammunition):
		return "Acabou a munição."
	var weapon := ItemCatalog.find(strike.weapon)
	if strike.needs_draw and weapon.takes_both_hands() and actor.sheet.equipment.has_shield():
		return "O escudo ocupa uma das mãos."
	return ""


## Explica por que o ataque não cabe mais neste turno, ou retorna vazio.
static func find_turn_problem(actor: Combatant, strike: Strike) -> String:
	if strike.needs_draw and not actor.has_interaction:
		return _NO_INTERACTION
	if strike.is_off_hand:
		if not actor.has_light_attack:
			return "Antes, ataque com a arma leve da outra mão."
		return "" if actor.has_bonus_action else "Já usou a ação bônus deste turno."
	if actor.attacks_left > 0:
		return "Precisa recarregar." if strike.weapon in actor.fired else ""
	return "" if actor.has_action else "Já usou a ação deste turno."


## Desconta do turno o que o ataque custa.
static func spend_turn(actor: Combatant, strike: Strike) -> void:
	if strike.is_off_hand:
		actor.has_bonus_action = false
		return
	if actor.attacks_left > 0:
		actor.attacks_left -= 1
	else:
		actor.has_action = false
		actor.attacks_left = actor.get_attack_count() - 1
		actor.fired.clear()
	if strike.is_slow:
		actor.fired.append(strike.weapon)
	if strike.is_light:
		actor.has_light_attack = true


## Deixa pronto para o ataque: saca a arma, se for o caso. O que se arremessa só sai da mochila na
## hora.
static func prepare(battle: Battle, actor: Combatant, strike: Strike) -> void:
	if actor.pack == null or not strike.needs_draw:
		return
	actor.has_interaction = false
	if not strike.is_thrown:
		_draw(actor, strike.weapon)
		_tell(battle, actor)


## Gasta a munição ou a arma arremessada.
static func consume(battle: Battle, actor: Combatant, strike: Strike) -> void:
	if actor.pack == null:
		return
	if not strike.ammunition.is_empty():
		actor.pack.remove(strike.ammunition)
		_note(actor.spent_ammunition, strike.ammunition)
	elif strike.is_thrown:
		_note(actor.thrown_weapons, strike.weapon)
		# Havendo outra igual na mochila, a da mão continua na mão.
		var can_fetch := strike.needs_draw or (actor.has_interaction and not strike.is_off_hand)
		if can_fetch and actor.pack.remove(strike.weapon):
			actor.has_interaction = false
			return
		actor.sheet.equipment.take(
			Equipment.OFF_HAND if strike.is_off_hand else Equipment.MAIN_HAND
		)
		_tell(battle, actor)


## Explica por que não dá para pôr ou tirar o escudo, ou retorna vazio.
static func find_shield_problem(actor: Combatant) -> String:
	if actor.pack == null:
		return "Não usa escudo."
	if actor.sheet.equipment.has_shield() or _find_shield(actor.pack) >= 0:
		return ""
	return "Não há escudo na mochila."


static func swap_shield(battle: Battle, actor: Combatant) -> void:
	var equipment := actor.sheet.equipment
	if equipment.has_shield():
		actor.pack.add_stack(equipment.take(Equipment.OFF_HAND))
	else:
		var shield := actor.pack.take(_find_shield(actor.pack))
		for removed in equipment.put(Equipment.OFF_HAND, shield):
			actor.pack.add_stack(removed)
	_tell(battle, actor)


## Fim da luta: todos voltam a empunhar o que tinham no começo. Quem fugiu deixa para trás o que
## arremessou.
static func leave(battle: Battle) -> void:
	for actor in battle.get_all():
		if actor.pack != null:
			if battle.outcome == Battle.VICTORY:
				recover(actor)
			restore_hands(actor)


## Recolhe o que arremessou e metade da munição. Retorna a quantidade de cada item.
static func recover(actor: Combatant) -> Dictionary[String, int]:
	var found := actor.thrown_weapons.duplicate()
	for item_id in actor.spent_ammunition:
		@warning_ignore("integer_division")
		var half := actor.spent_ammunition[item_id] / 2
		if half > 0:
			found[item_id] = half
	for item_id in found:
		actor.pack.add(item_id, found[item_id])
	actor.thrown_weapons.clear()
	actor.spent_ammunition.clear()
	return found


## Volta a empunhar o que tinha no começo da luta, se ainda o tiver.
static func restore_hands(actor: Combatant) -> void:
	var equipment := actor.sheet.equipment
	for slot: String in [Equipment.MAIN_HAND, Equipment.OFF_HAND]:
		var wanted: String = actor.first_hands.get(slot, "")
		var current := equipment.get_item(slot)
		if wanted.is_empty() or (current != null and current.id == wanted):
			continue
		var index := actor.pack.find(wanted)
		if index >= 0:
			for removed in equipment.put(slot, actor.pack.take(index)):
				actor.pack.add_stack(removed)


static func _create_strikes(actor: Combatant, item: Item, is_held: bool) -> Array[Strike]:
	var has_free_hand := actor.sheet.equipment.get_item(Equipment.OFF_HAND) == null
	var strikes: Array[Strike] = [Strike.from_weapon(actor.sheet, item.id, has_free_hand)]
	if not item.weapon.thrown.is_empty():
		strikes.append(Strike.from_weapon(actor.sheet, item.id, false, true))
	for strike in strikes:
		strike.needs_draw = not is_held
	return strikes


static func _create_off_hand_strikes(actor: Combatant, item: Item) -> Array[Strike]:
	var strikes: Array[Strike] = [Strike.from_weapon(actor.sheet, item.id, false, false, true)]
	if not item.weapon.thrown.is_empty():
		strikes.append(Strike.from_weapon(actor.sheet, item.id, false, true, true))
	return strikes


## Saca uma arma da mochila e guarda o que ela não deixa na mão. Quem larga um par de armas para usar
## um arco volta a ter as duas quando saca uma leve.
static func _draw(actor: Combatant, weapon: String) -> void:
	var equipment := actor.sheet.equipment
	var other := equipment.peek(Equipment.OFF_HAND)
	var stack := actor.pack.take(actor.pack.find(weapon))
	for removed in equipment.put(Equipment.MAIN_HAND, stack):
		actor.pack.add_stack(removed)
	if not other.is_empty() and equipment.get_item(Equipment.OFF_HAND) == null:
		actor.stowed_weapon = other.item
	elif ItemCatalog.find(weapon).weapon.light and other.is_empty():
		var index := actor.pack.find(actor.stowed_weapon)
		if index >= 0:
			equipment.put(Equipment.OFF_HAND, actor.pack.take(index))


static func _has(actor: Combatant, strike: Strike) -> bool:
	var slot := Equipment.OFF_HAND if strike.is_off_hand else Equipment.MAIN_HAND
	var held := actor.sheet.equipment.get_item(slot)
	if held != null and held.id == strike.weapon:
		return true
	return not strike.is_off_hand and actor.pack.has(strike.weapon)


static func _find_shield(pack: Inventory) -> int:
	return pack.get_stacks().find_custom(func(stack: Dictionary) -> bool:
		return not ItemCatalog.find(stack.item).shield.is_empty()
	)


static func _note(counts: Dictionary[String, int], item_id: String) -> void:
	counts[item_id] = counts.get(item_id, 0) + 1


static func _tell(battle: Battle, actor: Combatant) -> void:
	battle.tell("geared", {"combatant": actor.id})
