extends TestSuite
## A voz gravada de O sumiço de Téo: cada texto falado acha a sua, e a legenda troca de frase
## onde a voz troca.

const _CAMPAIGN := "res://campaigns/missing_villager"
const _SPOKEN := 53


func test_every_spoken_text_has_its_voice() -> void:
	var campaign := CampaignLoader.new().load_from(_CAMPAIGN)
	var spoken := _list_spoken(campaign)
	check(spoken.size() == _SPOKEN, "%d falas" % spoken.size())
	var index: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_CAMPAIGN.path_join("voice/pt_BR/index.json"))
	)
	check(index.lines.size() == _SPOKEN, "o índice não tem sobras: %d" % index.lines.size())
	var book := VoiceBook.new(_CAMPAIGN, NarrationSchema.DEFAULT_LANGUAGE)
	var minutes := 0.0
	for text: String in spoken:
		var speech := book.open(text)
		if speech == null or not speech.has_voice():
			check(false, "sem voz: %s" % text)
			continue
		var entry: Dictionary = index.lines[VoiceBook.get_key(text)]
		check(absf(speech.duration - entry.duration / 1000.0) < 0.01, "duração: %s" % entry.id)
		var marks: Array = entry.marks
		var letters: Array = marks.map(func(mark: Array) -> int: return int(mark[1]))
		check(letters == Array(Speech.split(text)), "as frases da regra do jogo: %s" % entry.id)
		check(speech.get_phrase_count() == marks.size(), "uma legenda por frase: %s" % entry.id)
		for phrase in mini(marks.size(), speech.get_phrase_count()):
			check(
				is_equal_approx(speech.get_phrase_time(phrase), marks[phrase][0] / 1000.0),
				"%s: a frase %d começa com a voz" % [entry.id, phrase]
			)
		minutes += speech.duration / 60.0
	check(minutes > 6.0 and minutes < 8.0, "perto de 7 minutos: %.1f" % minutes)


## Os textos que o mestre fala, sem repetir, como o gerador os acha.
func _list_spoken(campaign: Campaign) -> Dictionary[String, bool]:
	var spoken: Dictionary[String, bool] = {}
	for narration: Dictionary in campaign.narrations.values():
		if narration.shots.is_empty():
			_add(spoken, narration.text, narration.voice)
		for shot: Dictionary in narration.shots:
			_add(spoken, shot.text, shot.voice)
	for encounter: Dictionary in campaign.encounters.values():
		_add(spoken, encounter.description, encounter.voice)
	for places: Dictionary in [campaign.camps, campaign.inns]:
		for place: Dictionary in places.values():
			for night: Dictionary in place.get("nights", []):
				_add(spoken, night.text, night.voice)
	return spoken


func _add(spoken: Dictionary[String, bool], text: String, voice: Dictionary) -> void:
	if not text.is_empty() and not voice.off and voice.file.is_empty():
		spoken[text] = true
