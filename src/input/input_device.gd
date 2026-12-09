class_name InputDevice
## Identificação dos dispositivos de entrada.
##
## Controles usam o número dado pelo Godot (0 ou maior). Teclado e mouse formam um só
## dispositivo.

const NONE := -1
const KEYBOARD := -2

## Os testes desligam a leitura dos nomes, para não dependerem dos controles ligados no computador.
static var reads_names := true


static func get_display_name(device_id: int) -> String:
	match device_id:
		NONE:
			return ""
		KEYBOARD:
			return "Teclado e mouse"
	var joy_name := _read_name(device_id)
	return joy_name if not joy_name.is_empty() else "Controle %d" % (device_id + 1)


## Nome do botão ou da tecla que executa o comando no dispositivo.
static func get_button_name(device_id: int, command: MenuInput.Command) -> String:
	if device_id == KEYBOARD:
		match command:
			MenuInput.Command.BACK, MenuInput.Command.START:
				return "Esc"
			MenuInput.Command.JOURNAL:
				return "J"
			MenuInput.Command.INVENTORY:
				return "I"
			MenuInput.Command.PREVIOUS:
				return "Q"
			MenuInput.Command.NEXT:
				return "E"
			MenuInput.Command.MAP:
				return "M"
		return "Enter"
	var is_playstation := _is_playstation(device_id)
	match command:
		MenuInput.Command.CONFIRM:
			return "X" if is_playstation else "A"
		MenuInput.Command.BACK:
			return "O" if is_playstation else "B"
		MenuInput.Command.START:
			return "Options" if is_playstation else "Start"
		MenuInput.Command.JOURNAL:
			return "Triângulo" if is_playstation else "Y"
		MenuInput.Command.INVENTORY:
			return "Quadrado" if is_playstation else "X"
		MenuInput.Command.PREVIOUS:
			return "L1" if is_playstation else "LB"
		MenuInput.Command.NEXT:
			return "R1" if is_playstation else "RB"
		MenuInput.Command.MAP:
			if not is_playstation:
				return "Back"
			return "Create" if _read_name(device_id).to_lower().contains("dualsense") else "Share"
	return ""


static func _read_name(device_id: int) -> String:
	return Input.get_joy_name(device_id) if reads_names else ""


static func _is_playstation(device_id: int) -> bool:
	if device_id == NONE:
		return false
	var joy_name := _read_name(device_id).to_lower()
	for hint: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if joy_name.contains(hint):
			return true
	return false
