class_name Fighter
extends RefCounted
## Corpo de um participante da luta no mapa: anda de casa em casa, golpeia, sofre e cai.

const _STEP_DURATION := 0.15
const _LUNGE := 7.0
const _HURT_COLOR := Color(2.4, 1.3, 1.2)
const _HEAL_COLOR := Color(1.3, 1.9, 1.3)
const _HIDDEN_ALPHA := 0.45
const _FADE_DURATION := 0.5

var combatant: Combatant
## Nó que anda pelo mapa, e o desenho dentro dele.
var body: Node2D
var visual: BodyVisual


func _init(one: Combatant, map_body: Node2D, body_visual: BodyVisual) -> void:
	combatant = one
	body = map_body
	visual = body_visual
	visual.prepare_for_battle()


## Meio do espaço que ocupa.
func get_place() -> Vector2:
	return BattleGround.to_position(combatant.cell, combatant.size)


func face(point: Vector2) -> void:
	visual.face_toward(point - body.global_position)


## Anda até o ponto, sem seguir casas, para se posicionar.
func walk_to(point: Vector2) -> void:
	var distance := body.global_position.distance_to(point)
	if distance > 1.0:
		await _move([point], clampf(distance / 160.0, 0.1, 0.7))


func walk(path: Array) -> void:
	var points: Array[Vector2] = []
	for cell: Vector2i in path:
		points.append(BattleGround.to_position(cell, combatant.size))
	await _move(points, _STEP_DURATION)


func jump_to(point: Vector2) -> void:
	body.global_position = point
	body.reset_physics_interpolation()


## Golpeia na direção do ponto e espera o momento em que o golpe chega.
func strike(point: Vector2, weapon: String, is_ranged: bool) -> void:
	face(point)
	var delay := visual.strike(weapon, is_ranged)
	if not is_ranged:
		var lunge := (point - body.global_position).normalized() * _LUNGE
		var tween := visual.create_tween()
		tween.tween_property(visual, "position", lunge, delay).set_ease(Tween.EASE_IN)
		tween.tween_property(visual, "position", Vector2.ZERO, 0.2)
	await _wait(delay)


func flash(is_healing := false) -> void:
	visual.modulate = _HEAL_COLOR if is_healing else _HURT_COLOR
	visual.create_tween().tween_property(visual, "modulate", Color.WHITE, 0.35)
	if not is_healing:
		var tween := visual.create_tween()
		for offset: float in [3.0, -3.0, 2.0, 0.0]:
			tween.tween_property(visual, "position", Vector2(offset, 0.0), 0.05)


## Mostra no corpo se está de pé, no chão ou escondido.
func refresh() -> void:
	var is_lying := (
		combatant.conditions.has(Conditions.PRONE) or combatant.vitality.hit_points == 0
		or combatant.conditions.has(Conditions.UNCONSCIOUS)
	)
	if is_lying and not visual.is_down():
		visual.fall()
	elif not is_lying and visual.is_down():
		visual.get_up()
	if combatant.is_present():
		var is_unseen := combatant.is_hidden or combatant.conditions.has(Conditions.INVISIBLE)
		body.modulate.a = _HIDDEN_ALPHA if is_unseen else 1.0


## Troca no desenho a arma e o escudo.
func show_gear() -> void:
	(visual as CharacterVisual).display(combatant.sheet)


## Some do mapa, morto ou em fuga.
func vanish() -> void:
	var tween := body.create_tween()
	tween.tween_property(body, "modulate:a", 0.0, _FADE_DURATION)
	tween.tween_callback(body.hide)


func _move(points: Array[Vector2], duration: float) -> void:
	# No passo da física, como o resto do jogo anda.
	var tween := body.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var from := body.global_position
	for point in points:
		tween.tween_callback(visual.face_toward.bind(point - from))
		tween.tween_property(body, "global_position", point, duration)
		from = point
	visual.pace = 0.85
	await tween.finished
	visual.pace = 0.0


func _wait(seconds: float) -> void:
	await body.get_tree().create_timer(seconds, false).timeout
