class_name ShelfAction
extends RefCounted
## Uma linha do menu de um item. Pode ter um valor entre setas, como a quantidade ou quem recebe.

var title: String
## Valores entre setas. Vazio, se a linha só confirmar.
var options: Array[String] = []
var choice := 0
## Recebe a posição do valor escolhido e retorna o motivo de a ação não ser possível, ou vazio.
var find_problem: Callable
## Recebe a posição do valor escolhido, executa e retorna o motivo da recusa, ou vazio. Uma linha que
## só ajusta as outras não tem.
var run: Callable
## Não tem volta: pede para confirmar outra vez.
var is_final := false


func _init(
	action_title: String, when_run := Callable(), problem_finder := Callable(),
	values: Array[String] = []
) -> void:
	title = action_title
	run = when_run
	find_problem = problem_finder
	options = values


func get_problem() -> String:
	return find_problem.call(choice) if find_problem.is_valid() else ""


func execute() -> String:
	return run.call(choice)


func adjust(step: int) -> void:
	if not options.is_empty():
		choice = wrapi(choice + step, 0, options.size())
