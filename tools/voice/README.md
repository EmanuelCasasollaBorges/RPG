# Gerador da voz do mestre

Lê os textos que o mestre fala nas campanhas e grava um arquivo de som para cada um. É uma ferramenta de quem desenvolve:
**o jogo não precisa dela**, nem de internet, conta ou assinatura. Ele só toca os arquivos prontos.

Sem nada instalado, `status`, `check` e os testes já funcionam com qualquer Python a partir do 3.9.

```sh
cd tools/voice
python3 narrator.py status      # o que falta, o que mudou e o que sobra
python3 narrator.py generate    # grava só o que falta ou mudou
python3 narrator.py check       # confere duração, volume, formato e marcas de cada arquivo
python3 narrator.py sample      # amostras dos oito estilos, em três graves, para ouvir antes de gravar
```

Sem dizer a campanha, vale para todas as de `campaigns`. Para uma só, ou de outra pasta:
`python3 narrator.py status /caminho/da/campanha`.

Para as dicas importantes do tutorial, use `python3 narrator.py generate ../../data/tips` e depois
`python3 narrator.py check ../../data/tips`, a partir desta pasta.

## Instalar a voz

O Piper e a voz ficam dentro desta pasta, em `.venv` e `models`, fora do Git. Apagar as duas desinstala tudo.

```sh
cd tools/voice
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/python -m piper_tts.download_voices pt_BR-cadu-medium --data-dir models
.venv/bin/python narrator.py sample
.venv/bin/python narrator.py generate
cd ../.. && godot --headless --path . --import
```

São 184 MB de programa e 63 MB de voz, instalados em 9 de dezembro de 2026. A última linha faz o Godot importar os
arquivos novos, que ficam com um quinto do tamanho.

| Parte | Licença |
| --- | --- |
| Piper (`piper-tts`) e eSpeak NG | GPL-3.0-or-later. Vale para o programa, que não vai no jogo |
| Arquivo da voz `pt_BR-cadu-medium` | MIT, do repositório das vozes. Também não vai no jogo |
| Gravações da Cadu e do modelo de onde ela foi treinada | Domínio público (CC0) |
| **Os áudios gerados** | Podem ir no jogo, inclusive à venda. Os créditos citam a voz por cortesia |

Onde cada licença foi conferida: [docs/NARRATION_DESIGN.md](../../docs/NARRATION_DESIGN.md#instalada-e-aprovada).

Por que esta voz, e o que foi comparado: [docs/NARRATION_DESIGN.md](../../docs/NARRATION_DESIGN.md#a-voz).

## O que ele faz

- **Procura** em narrações, tomadas, encontros, noites e efeitos `narrate`. Um texto repetido é gravado uma vez. Quem tem
  `"off": true` ou gravação própria em `file` fica de fora.
- **Grava uma frase por vez** e as junta com as pausas do estilo. Por isso sabe o instante exato em que cada uma começa,
  e as legendas o acompanham.
- **Iguala o volume**, tira o silêncio das pontas e confere o resultado. Uma fala cortada, muda ou distorcida não é
  gravada: aparece no relatório, e as outras seguem.
- **Anota** em `voice/<idioma>/index.json`, dentro da campanha, depois de cada fala. Se parar no meio, continua de onde
  estava.
- **Regrava** só o que mudou: o texto, a pronúncia, o estilo ou a voz.
- **Não apaga nem sobrescreve o que não fez.** Um arquivo editado à mão é reconhecido e fica. O de um texto que a campanha
  não tem mais só sai com `generate --prune`.

`--only narrations/opening` limita às falas que começam assim. `--report arquivo.txt` guarda o relatório. O programa
termina com código 1 se houver algum problema.

## Ouvir as amostras

`narrator.py sample` grava, em `samples/<voz>/<campanha>/`, cada estilo dizendo uma fala da campanha e o mesmo texto, em
três graves: 48 arquivos e um `samples.json`. As falas e os graves ficam em `sample_lines.json`. Para tocar:

```sh
godot --path . res://demos/voice_samples/voice_samples.tscn
```

Funciona com teclado, controle ou mouse. **Voz** troca o grave, e a amostra que estava tocando recomeça nele. **Música**
toca a lista de mistério por baixo, abaixando como no jogo. **Eco** liga e desliga o eco discreto do canal da voz, o
mesmo do jogo, só enquanto o player está aberto. Esc para tudo.

## Ajustar

`narrator.json` tem a voz de cada idioma e o que cada estilo significa:

| Opção | Faz |
| --- | --- |
| `speed` | Velocidade da fala. 1 é a da voz original |
| `tone` | Tom. Menos que 1 é mais grave, no mesmo ritmo. O da voz e o do estilo se multiplicam |
| `variation`, `rhythm` | Quanto a entonação e a duração das sílabas variam. A ficha da voz recomenda 0,5 e 0,333 |
| `comma_pause`, `colon_pause` | Pausa mínima nas vírgulas e nos dois-pontos, em milissegundos. 0 deixa a da voz |
| `sentence_pause`, `paragraph_pause`, `end_pause` | Silêncios, em milissegundos |
| `loudness` | Volume da voz, em decibéis, sem contar as pausas |

Para uma palavra lida errado, crie `voice/<idioma>/pronunciation.json` na campanha: `{"sopa": "sópa"}`. Só a voz muda.
A legenda continua como foi escrita. Quando um acento não basta, escreva os fonemas: `{"ruivo": "[[ xˈuɪvʊ ]]"}`. Para
ver como a voz lê uma palavra:

```sh
.venv/bin/python -c "from piper_tts import PiperVoice as V; print(V.load('models/pt_BR-cadu-medium.onnx').phonemize('ruivo'))"
```

Para comparar outra voz já baixada: `narrator.py sample --model pt_BR-jeff-medium`.

## Outra tecnologia

`engines.py` tem uma classe por tecnologia, com um método: recebe uma frase e devolve o som. Se a nova precisar de uma
chave, leia-a de uma variável de ambiente. **Nunca a escreva em um arquivo do repositório.**

A tecnologia `beep` grava apitos do tamanho das frases. Serve para conferir legendas e cenas sem instalar nada. Use-a em
uma cópia da campanha, para não misturar apitos com a voz.

## Testes

```sh
python3 -m unittest
```
