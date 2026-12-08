class_name SaveTexts
## Textos sobre salvamentos: datas, tempos e quando foi o último.


## Tempo de jogo, como "2 h 05 min".
static func get_played(seconds: int) -> String:
	@warning_ignore("integer_division")
	var minutes := seconds / 60
	@warning_ignore("integer_division")
	var hours := minutes / 60
	return "%d h %02d min" % [hours, minutes % 60] if hours > 0 else "%d min" % minutes


## Data e hora no fuso do computador, como "08/12/2026 às 21:30".
static func get_date(unix_time: int) -> String:
	var bias: int = Time.get_time_zone_from_system().bias
	var date := Time.get_datetime_dict_from_unix_time(unix_time + bias * 60)
	return "%02d/%02d/%d às %02d:%02d" % [
		date.day, date.month, date.year, date.hour, date.minute
	]


## Há quanto tempo foi a última gravação. `minutes` é -1 se não houve nenhuma.
static func get_last(minutes: int) -> String:
	if minutes < 0:
		return "Esta aventura ainda não foi salva."
	if minutes == 0:
		return "Salva há menos de um minuto."
	return "Salva há %d %s." % [minutes, "minuto" if minutes == 1 else "minutos"]


## O que se perde ao sair sem gravar.
static func get_loss(minutes: int) -> String:
	if minutes < 0:
		return "Nada desta aventura foi salvo ainda, e tudo se perde."
	if minutes == 0:
		return "O que aconteceu no último minuto se perde."
	return "O que aconteceu nos últimos %d minutos se perde." % (minutes + 1)
