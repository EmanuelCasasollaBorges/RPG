"""Testes do gerador, sem nenhuma tecnologia de voz: `python3 -m unittest` nesta pasta."""

import array
import contextlib
import io
import json
import os
import shutil
import tempfile
import unittest

import campaign_texts
import engines
import narrator
import sound
import voice_index

_HERE = os.path.dirname(os.path.abspath(__file__))
_TEXT = "O portão range. Alguém espera.\n\nNinguém fala…"


class NarratorTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.directory)
        self.campaign = os.path.join(self.directory, "tale")
        self.folder = os.path.join(self.campaign, "voice", "pt_BR")
        self.write("campaign.json", {"id": "tale"})
        self.write("narrations/all.json", [
            {"id": "gate", "text": _TEXT, "voice": {"style": "mystery"}},
            {"id": "road", "shots": [{"title": "Um"}, {"text": "A estrada acaba aqui."}]},
            {"id": "own", "text": "Gravada por gente.", "voice": {"file": "own.ogg"}},
            {"id": "mute", "text": "Calada.", "voice": {"off": True}},
            {"id": "again", "text": "A estrada acaba aqui."},
        ])
        self.write("encounters/wolves.json", {"id": "wolves", "description": "Lobos na trilha."})
        self.write("camps/den.json", {"id": "den", "nights": [{"id": "howl", "text": "Um uivo."}]})
        self.write("dialogues/ana.json", {"id": "ana", "nodes": [
            {"text": "Oi.", "effects": [{"narrate": "Ela fecha a porta."}]}
        ]})

    def write(self, path, content):
        path = os.path.join(self.campaign, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as file:
            file.write(content if isinstance(content, str) else json.dumps(content))

    def run_tool(self, *arguments):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = narrator.main([arguments[0], self.campaign, "--engine", "beep", *arguments[1:]])
        return code, output.getvalue()

    def open_index(self):
        return voice_index.VoiceIndex(self.campaign, "pt_BR")

    def get_entry(self, text):
        return self.open_index().lines[voice_index.get_key(text)]

    def test_finds_everything_that_is_spoken(self):
        lines, notices = campaign_texts.read_campaign(self.campaign)
        self.assertEqual([line.id for line in lines], [
            "narrations/gate", "narrations/road/2", "encounters/wolves", "camps/den/howl",
            "dialogues/ana/narrate1",
        ])
        self.assertEqual([line.style for line in lines][:2], ["mystery", "calm"])
        self.assertEqual(notices, [])

    def test_each_npc_speaks_with_its_own_voice(self):
        self.write("npcs/n1.json", {"id": "n1", "name": "Bia", "dialogue": "bia"})
        self.write("dialogues/bia.json", {"id": "bia", "nodes": [{"id": "a", "text": "Bom dia."}]})
        self.write("quests/q1.json", {"id": "q1", "description": "Ache a ponte.", "objectives": []})
        without, _notices = campaign_texts.read_campaign(self.campaign)
        self.assertNotIn("dialogues/bia/a", [line.id for line in without], "sem elenco, só o mestre")
        cast = {"n1": {"tone": 1.2, "speed": 1.1}, "default": {"tone": 1.0}}
        lines, _notices = campaign_texts.read_campaign(self.campaign, cast)
        voices = {line.id: line.cast for line in lines}
        self.assertEqual(voices["dialogues/bia/a"], cast["n1"])
        self.assertIsNone(voices["quests/q1"], "o mestre explica a missão")
        self.assertIsNone(voices["dialogues/ana/narrate1"], "o mestre narra o efeito")
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "narrator.json"),
                  encoding="utf-8") as file:
            config = json.load(file)["voices"]["pt_BR"]
        voice = narrator.Voice("pt_BR", config, "", "beep")
        sentences = ["Bom dia."]
        plain = voice.get_recipe("calm", sentences)
        self.assertNotEqual(plain, voice.get_recipe("calm", sentences, 1.2, 1.1))
        self.assertEqual(plain, voice.get_recipe("calm", sentences, None, 1.0), "o mestre não muda")

    def test_same_text_with_two_styles_is_noticed(self):
        self.write("narrations/more.json", {
            "id": "more", "text": "Lobos na trilha.", "voice": {"style": "danger"}
        })
        _lines, notices = campaign_texts.read_campaign(self.campaign)
        self.assertEqual(len(notices), 1)

    def test_sentences_follow_the_rule_of_the_game(self):
        self.assertEqual(campaign_texts.split_sentences(_TEXT), [0, 16, 32])
        self.assertEqual(campaign_texts.split_sentences('"Quem é?" Nada. 1.5 léguas'), [0, 10, 16])
        self.assertEqual(campaign_texts.split_sentences(""), [0])

    def test_generates_only_what_is_needed(self):
        self.assertEqual(self.run_tool("generate")[0], 0)
        self.assertEqual(len(self.open_index().lines), 5)
        self.assertEqual(self.run_tool("check"), (0, "tale, pt_BR, beep\n"))
        times = self.read_times()
        self.assertIn("Geradas: 0.", self.run_tool("generate")[1])
        self.assertEqual(self.read_times(), times)

        self.write("encounters/wolves.json", {"id": "wolves", "description": "Lobos famintos."})
        self.assertIn("texto mudou: encounters/wolves", self.run_tool("status")[1])
        self.assertIn("Geradas: 1.", self.run_tool("generate")[1])
        self.assertEqual({**self.read_times(), **times}, self.read_times(), "nada foi refeito")

    def read_times(self):
        return {
            name: os.stat(os.path.join(self.folder, name)).st_mtime_ns
            for name in os.listdir(self.folder) if name.endswith(".wav")
        }

    def test_marks_are_where_each_sentence_begins(self):
        self.run_tool("generate")
        entry = self.get_entry(_TEXT)
        self.assertEqual([mark[1] for mark in entry["marks"]], [0, 16, 32])
        samples, rate = sound.read(os.path.join(self.folder, entry["file"]))
        self.assertAlmostEqual(entry["duration"], len(samples) * 1000 / rate, delta=1)
        for time, _letter in entry["marks"][1:]:
            at = int(time * rate / 1000)
            self.assertEqual(max(map(abs, samples[at - 2000:at - 50])), 0, "silêncio antes")
            self.assertGreater(max(map(abs, samples[at:at + 2000])), 1000, "voz depois")
        pauses = narrator._list_pauses(_TEXT, [0, 16, 32], {
            "sentence_pause": 1, "paragraph_pause": 2, "end_pause": 3
        })
        self.assertEqual(pauses, [1, 2, 3])

    def test_deeper_tone_keeps_the_pace(self):
        with open(os.path.join(_HERE, "narrator.json"), encoding="utf-8") as file:
            config = json.load(file)["voices"]["pt_BR"]
        durations = []
        for tone in (1.0, 0.9):
            voice = narrator.Voice("pt_BR", dict(config, tone=tone), "", "beep")
            samples, rate, _marks = voice.say("a" * 60, "calm", ["a" * 60])
            durations.append(len(samples) / rate)
            self.assertEqual(rate, round(engines.Beep.RATE * tone))
        self.assertAlmostEqual(durations[0], durations[1], delta=0.02)

    def test_style_or_voice_change_asks_for_another_take(self):
        self.run_tool("generate")
        self.write("camps/den.json", {"id": "den", "nights": [
            {"id": "howl", "text": "Um uivo.", "voice": {"style": "suspense"}}
        ]})
        self.assertIn("voz ou estilo mudou: camps/den/howl", self.run_tool("status")[1])
        self.assertIn("Geradas: 1.", self.run_tool("generate")[1])
        self.assertEqual(self.get_entry("Um uivo.")["style"], "suspense")

    def test_pronunciation_changes_the_voice_and_not_the_text(self):
        self.run_tool("generate")
        self.write("voice/pt_BR/pronunciation.json", {"Lobos": "Lôbos", "Um": "Hum"})
        output = self.run_tool("status")[1]
        self.assertIn("voz ou estilo mudou: encounters/wolves", output)
        self.assertIn("voz ou estilo mudou: camps/den/howl", output)
        self.assertNotIn("narrations/road", output)
        self.run_tool("generate")
        self.assertIn(voice_index.get_key("Lobos na trilha."), self.open_index().lines)

    def test_written_phonemes_keep_the_punctuation(self):
        os.makedirs(self.folder)
        with open(os.path.join(self.folder, "pronunciation.json"), "w", encoding="utf-8") as file:
            json.dump({"ruivo": "[[ xˈuɪvʊ ]]"}, file)
        with open(os.path.join(_HERE, "narrator.json"), encoding="utf-8") as file:
            job = narrator.open_jobs(self.campaign, json.load(file), "", "beep")[0][0]
        self.assertEqual(
            job.get_sentences("Um rapaz ruivo, preto de carvão. Ruivo não."),
            ["Um rapaz [[ xˈuɪvʊ, ]] preto de carvão.", "Ruivo não."],
        )

    def test_pauses_inside_sentences(self):
        clauses = narrator.find_clauses("Bate na pedra: três vezes, e silêncio.")
        self.assertEqual([option for option, _place in clauses], ["colon_pause", "comma_pause"])
        self.assertAlmostEqual(clauses[0][1], 11 / 29)
        self.assertEqual(narrator.find_clauses("Nada, nada."), [("comma_pause", 0.5)])
        self.assertEqual(len(narrator.find_clauses("Um [[ xˈuɪvʊ, ]] e só.")), 1)
        rate = 1000
        voiced = array.array("h", [8000, -8000] * 100)
        tail = array.array("h", bytes(2 * 50))
        speech = tail + voiced + array.array("h", bytes(400)) + voiced
        speech += array.array("h", bytes(200)) + voiced + tail
        longer, count = sound.widen_pauses(speech, rate, [500, 400], [0.3, 0.7])
        self.assertEqual((len(longer), count), (len(speech) + 300, 1))
        self.assertEqual(longer[250:750], array.array("h", bytes(1000)))
        self.assertNotEqual(longer[750], 0)
        # Uma pausa de 100 ms pode ser de uma consoante e fica como está. Cada pausa serve a um sinal.
        self.assertEqual(sound.widen_pauses(speech, rate, [500], [0.7]), (speech, 0))
        self.assertEqual(sound.widen_pauses(speech, rate, [500, 500], [0.3, 0.33])[1], 1)
        self.assertEqual(sound.widen_pauses(speech, rate, [0, 0], [0.3, 0.7]), (speech, 0))

    def test_files_edited_by_hand_are_kept(self):
        self.run_tool("generate")
        path = os.path.join(self.folder, self.get_entry("Um uivo.")["file"])
        samples, rate = sound.read(path)
        sound.write(path, array.array("h", [sample // 2 for sample in samples]), rate)
        edited = voice_index.get_sum(path)
        self.write("camps/den.json", {"id": "den", "nights": [
            {"id": "howl", "text": "Um uivo.", "voice": {"style": "danger"}}
        ]})
        self.assertIn("arquivo editado à mão: camps/den/howl", self.run_tool("status")[1])
        self.run_tool("generate")
        self.write("camps/den.json", {"id": "den"})
        self.run_tool("generate", "--prune")
        self.assertEqual(voice_index.get_sum(path), edited)

    def test_old_takes_leave_only_when_asked(self):
        self.run_tool("generate")
        path = os.path.join(self.folder, self.get_entry("Um uivo.")["file"])
        self.write("camps/den.json", {"id": "den"})
        self.run_tool("generate")
        self.assertTrue(os.path.exists(path))
        self.assertIn("Tiradas do índice: 1.", self.run_tool("generate", "--prune")[1])
        self.assertFalse(os.path.exists(path))

    def test_unknown_file_is_never_overwritten(self):
        name = "camps_den_howl_%s.wav" % voice_index.get_key("Um uivo.")[:8]
        self.write("voice/pt_BR/" + name, "de outra pessoa")
        code, output = self.run_tool("generate")
        self.assertEqual(code, 1)
        self.assertIn("não está no índice", output)
        self.assertIn("Geradas: 4. Ainda sem voz: 1.", output, "as outras seguem")
        with open(os.path.join(self.folder, name), encoding="utf-8") as file:
            self.assertEqual(file.read(), "de outra pessoa")

    def test_broken_index_is_not_replaced(self):
        self.write("voice/pt_BR/index.json", "{ estragado")
        self.assertEqual(self.run_tool("generate")[0], 1)
        with open(os.path.join(self.folder, "index.json"), encoding="utf-8") as file:
            self.assertEqual(file.read(), "{ estragado")

    def test_check_finds_bad_files(self):
        self.run_tool("generate")
        entry = self.get_entry(_TEXT)
        path = os.path.join(self.folder, entry["file"])
        samples, rate = sound.read(path)
        for content, problem in (
            (samples[:rate // 2], "cortada"),
            (array.array("h", bytes(2 * len(samples))), "baixa demais"),
            (array.array("h", [sound.MAX_SAMPLE] * len(samples)), "distorcida"),
        ):
            sound.write(path, content, rate)
            code, output = self.run_tool("check")
            self.assertEqual(code, 1)
            self.assertIn(problem, output)
        with open(path, "wb") as file:
            file.write(b"nada")
        self.assertIn("não é um WAV", self.run_tool("check")[1])
        os.remove(path)
        self.assertIn("não existe", self.run_tool("check")[1])
        self.assertIn("Geradas: 1.", self.run_tool("generate")[1])

    def test_interrupted_work_continues(self):
        real = engines.Beep.say
        calls = []

        def fail_later(engine, text, settings):
            calls.append(text)
            if len(calls) > 4:
                raise KeyboardInterrupt
            return real(engine, text, settings)

        engines.Beep.say = fail_later
        self.addCleanup(setattr, engines.Beep, "say", real)
        with self.assertRaises(KeyboardInterrupt):
            self.run_tool("generate")
        engines.Beep.say = real
        self.assertEqual(len(self.open_index().lines), 2)
        self.assertIn("Geradas: 3.", self.run_tool("generate")[1])
        self.assertEqual(self.run_tool("check")[0], 0)

    def test_hundreds_of_lines(self):
        self.write("narrations/many.json", [
            {"id": "n%d" % number, "text": "Linha %d." % number} for number in range(400)
        ])
        self.assertIn("Geradas: 405.", self.run_tool("generate")[1])
        self.assertIn("Geradas: 0.", self.run_tool("generate")[1])

    def test_only_and_report_and_sample(self):
        report = os.path.join(self.directory, "report.txt")
        output = self.run_tool("generate", "--only", "narrations/", "--report", report)[1]
        self.assertIn("Geradas: 2. Ainda sem voz: 3.", output)
        with open(report, encoding="utf-8") as file:
            self.assertEqual(file.read(), output)
        samples = os.path.join(self.directory, "samples")
        self.assertEqual(self.run_tool("sample", "--out", samples)[0], 0)
        folder = os.path.join(samples, "beep", "tale")
        with open(os.path.join(folder, "samples.json"), encoding="utf-8") as file:
            content = json.load(file)
        self.assertEqual(content["default_tone"], "grave")
        # Os dois estilos que a campanha usa ganham uma fala dela. Todos dizem o mesmo texto.
        kinds = [(sample["style"], sample["kind"]) for sample in content["samples"]]
        self.assertEqual(kinds[:4], [
            ("calm", "campaign"), ("calm", "shared"), ("mystery", "campaign"), ("mystery", "shared")
        ])
        self.assertEqual(len(kinds), 10)
        gate = content["samples"][2]
        self.assertEqual(gate["line"], "narrations/gate")
        files = gate["files"]
        self.assertEqual(sorted(files), ["grave", "mais_grave", "natural"])
        self.assertEqual([part["text"] for part in files["grave"]["subtitles"]], [
            "O portão range.", "Alguém espera.", "Ninguém fala…"
        ])
        # Mais grave, no mesmo ritmo.
        rates = [sound.read(os.path.join(folder, files[tone]["file"]))[1] for tone in files]
        self.assertEqual(rates, sorted(rates, reverse=True))
        self.assertLess(rates[2], rates[0])
        self.assertAlmostEqual(files["mais_grave"]["duration"], files["natural"]["duration"], -2)
        self.assertEqual(len(os.listdir(folder)), 31)

    def test_game_campaigns_can_be_read(self):
        folder = os.path.join(_HERE, "..", "..", "campaigns")
        for name in os.listdir(folder):
            if os.path.isdir(os.path.join(folder, name)):
                lines, notices = campaign_texts.read_campaign(os.path.join(folder, name))
                self.assertTrue(lines)
                self.assertEqual(notices, [])
                for line in lines:
                    self.assertIn(line.style, campaign_texts.STYLES)


if __name__ == "__main__":
    unittest.main()
