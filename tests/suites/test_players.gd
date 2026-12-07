extends TestSuite

const KEYBOARD := InputDevice.KEYBOARD


func test_open_roster_assigns_each_controller_once() -> void:
	for device in DEVICES:
		check(PlayerRoster.claim(device), "controle %d entra" % device)
	check(not PlayerRoster.claim(0), "controle repetido é recusado")
	check(not PlayerRoster.claim(9), "quinto controle é recusado")
	check(not PlayerRoster.claim(KEYBOARD), "teclado é recusado com a sala cheia")

	PlayerRoster.release(1)
	check(PlayerRoster.get_occupied_slots().size() == 3, "sair libera a vaga")
	PlayerRoster.claim(9)
	check(PlayerRoster.find_by_device(9).index == 1, "vaga liberada é reutilizada")


func test_keyboard_is_always_player_one() -> void:
	PlayerRoster.claim(5)
	check(PlayerRoster.find_commanded_by(KEYBOARD).index == 0, "teclado auxilia o jogador 1")

	check(PlayerRoster.claim(KEYBOARD), "teclado entra depois de um controle")
	check(PlayerRoster.find_by_device(KEYBOARD).index == 0, "teclado fica com a vaga 1")
	check(PlayerRoster.find_by_device(5).index == 1, "controle passa para a vaga 2")
	check(PlayerRoster.get_occupied_slots().size() == 2, "são dois jogadores")


func test_locked_roster_keeps_player_without_controller() -> void:
	PlayerRoster.claim(0)
	PlayerRoster.claim(1)
	PlayerRoster.lock()
	check(not PlayerRoster.claim(2), "ninguém novo entra")

	Input.joy_connection_changed.emit(1, false)
	check(PlayerRoster.get_slots()[1].is_missing_controller(), "jogador permanece sem controle")
	check(not PlayerRoster.claim(0), "quem já joga não assume outro personagem")
	check(not PlayerRoster.claim(KEYBOARD), "teclado não assume a vaga 2")
	check(PlayerRoster.claim(2), "controle livre assume a vaga")
	check(PlayerRoster.find_by_device(2).index == 1, "a vaga assumida é a do jogador 2")

	Input.joy_connection_changed.emit(0, false)
	check(PlayerRoster.claim(KEYBOARD), "teclado assume a vaga 1")


func test_sheet_belongs_to_one_player() -> void:
	PlayerRoster.claim(0)
	PlayerRoster.claim(1)
	var slots := PlayerRoster.get_slots()
	var sheet := create_sheet("Ana")
	sheet.id = "ana"

	check(PlayerRoster.choose_sheet(slots[0], sheet), "primeiro jogador escolhe")
	check(not PlayerRoster.choose_sheet(slots[1], sheet), "segundo jogador é recusado")
	check(not PlayerRoster.is_everyone_ready(), "falta o segundo jogador")
	PlayerRoster.choose_sheet(slots[0], null)
	check(PlayerRoster.choose_sheet(slots[1], sheet), "personagem liberado pode ser escolhido")


func test_reopening_keeps_players_and_clears_sheets() -> void:
	PlayerRoster.claim(0)
	PlayerRoster.claim(1)
	PlayerRoster.choose_sheet(PlayerRoster.get_slots()[0], create_sheet("Ana"))
	PlayerRoster.lock()
	Input.joy_connection_changed.emit(1, false)
	PlayerRoster.open()
	check(PlayerRoster.get_occupied_slots().size() == 1, "só permanece quem tem controle")
	check(PlayerRoster.get_slots()[0].sheet == null, "personagem é escolhido de novo")
