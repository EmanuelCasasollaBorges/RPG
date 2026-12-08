class_name ItemUse
## O que um item faz em quem o recebe. As mesmas contas valem na luta e fora dela.


## Explica por que o item não ajudaria, ou retorna vazio se algum dos efeitos dele servir.
static func find_problem(item: Item, vitality: Vitality) -> String:
	if item.use.is_empty():
		return "Não é de usar assim."
	if vitality.is_dead:
		return "Não ajuda quem morreu."
	if item.use.effects.any(_is_useful.bind(vitality)):
		return ""
	return "Não faria efeito agora."


## Aplica os efeitos e conta o que cada um fez: `effect`, que é o nome dele no `ItemSchema`, e
## `amount` ou `condition`. Os que não serviram ficam de fora.
static func apply(
	item: Item, vitality: Vitality, roller: DiceRoller, roll_id: String, user: String, player: int
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for effect: Dictionary in item.use.effects:
		if not _is_useful(effect, vitality):
			continue
		if effect.has("heal"):
			var request := DiceRequest.new(
				roll_id, DiceExpression.parse(effect.heal), user, player
			)
			request.purpose = "Cura: %s" % item.name
			var woke_up := vitality.hit_points == 0
			results.append({
				"effect": "heal", "amount": vitality.heal(roller.roll(request).total),
				"woke_up": woke_up,
			})
		elif effect.has("temporary"):
			vitality.gain_temporary(effect.temporary)
			results.append({"effect": "temporary", "amount": effect.temporary})
		elif effect.has("cure"):
			vitality.conditions.remove_all(effect.cure)
			results.append({"effect": "cure", "condition": effect.cure})
		elif effect.has("stabilize"):
			vitality.stabilize()
			results.append({"effect": "stabilize"})
		elif effect.has("ward"):
			vitality.wards.append(effect.ward)
			results.append({"effect": "ward", "threat": effect.ward})
	return results


static func _is_useful(effect: Dictionary, vitality: Vitality) -> bool:
	if effect.has("heal"):
		return vitality.hit_points < vitality.max_hit_points
	if effect.has("temporary"):
		return vitality.temporary_hit_points < effect.temporary
	if effect.has("cure"):
		return vitality.conditions.has(effect.cure)
	if effect.has("stabilize"):
		return vitality.is_dying
	return effect.ward not in vitality.wards
