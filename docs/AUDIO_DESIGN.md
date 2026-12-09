# Áudio

Como o jogo toca música, ambientes e efeitos: o que cada parte faz, o formato dos dados, as escolhas de som e como
acrescentar outros. As licenças estão em [assets/audio/CREDITS.md](../assets/audio/CREDITS.md), e o que uma campanha pode escrever,
em [CAMPANHAS.md](CAMPANHAS.md).

## Identidade sonora

- **Instrumentos:** alaúde, harpa, flauta, cordas e percussão na vila, na taverna e no acampamento; orquestra e coro
  nas lutas importantes e nos finais.
- **Ambiente presente, nunca na frente.** A floresta, o fogo e a água ficam cerca de 14 dB abaixo da música.
- **Menus de madeira, couro e papel.** Nada eletrônico. São os sons mais repetidos, e por isso os mais baixos.
- **Uma harpa só para os avisos.** Missões, descobertas, acertos críticos e salvamento usam motivos curtos no mesmo
  instrumento e na mesma tonalidade, ré. São composições originais deste projeto.
- **Silêncio faz parte.** Entre uma faixa e outra da exploração há alguns segundos só com o ambiente, e a campanha
  pode pedir silêncio em um momento forte.
- **Os heróis não têm voz.** A ficha não diz que voz cada um teria, e escolher uma por conta própria erraria com
  alguém. Eles têm passos, golpes e quedas. Os bandidos, que são do jogo, têm vozes variadas.

## Partes

```
                       data/audio (JSON)
                             │
     eventos ────────▶ AudioManager ─┬─ MusicPlayer      uma música por vez, com passagem suave
        ▲                    ▲       ├─ AmbiencePlayer   camadas, chamados soltos e fontes do mapa
        │                    │       └─ SoundPlayer      efeitos e menus, com limites
 Story: soundscape_changed   │
                  world e ui, pelo identificador do som
```

| Parte | Papel |
| --- | --- |
| `AudioManager` (autoload) | Única porta do áudio: canais, volumes, redução da música e os três tocadores. Liga eventos a sons, conforme `data/audio/cues` |
| `AudioLibrary` e `AudioSchema` | Leem e conferem `data/audio`. Nenhum outro módulo conhece um arquivo de som |
| `StreamCache` | Abre os arquivos. Um ausente ou ilegível é avisado uma vez e vira silêncio |
| `SoundPlayer` | Efeitos: variações, limites, prioridades e grupos |
| `MusicPlayer` | Listas de faixas, passagens, retomada e silêncio |
| `AmbiencePlayer` | Som do lugar e fontes com posição |
| `SoundSource` (nó) | Marca, em uma cena, de onde vem um som: fogo, água, forja, ovelha |
| `AudioSettings`, em `settings` | Volumes gravados no computador |
| `Soundscape`, em `story` | Diz o que a campanha e o mestre querem ouvir agora |
| `WorldSounds` e `BattleSounds`, em `world` | Passos, objetos, itens e golpes, no momento da animação |
| `MenuSounds`, em `ui` | Seleção, confirmar, voltar e recusar: um som por comando, e só se algo mudou |
| `SoundMenu`, em `ui` | Tela de volumes, nas configurações e na pausa |

Regras:

- `combat`, `story`, `campaign`, `characters` e `creatures` **não usam** o áudio. A história publica eventos, os
  corpos avisam por sinal quando o pé toca o chão, e o motor de combate continua só contando fatos.
- `world` e `ui` pedem um som pelo **identificador** (`AudioManager.play_at("chest_open", posição)`), nunca pelo arquivo.
- O áudio nunca decide nada. Um som que falta não muda o jogo, e um resultado só é ouvido depois que o motor o
  autorizou.

## Canais

`default_bus_layout.tres` define os canais do Godot. Todos passam por `Master`, que tem um limitador para a soma nunca
distorcer.

| Canal | Conteúdo | Com o jogo pausado |
| --- | --- | --- |
| `Music` | Trilha | Continua, mais baixa |
| `Ambience` | Som do lugar | Para e volta de onde parou |
| `Effects` | Passos, objetos, golpes e magias | Para e volta de onde parou |
| `Interface` | Menus, dados e avisos | Continua |
| `Voice` | Narração falada | Para e volta de onde parou |

**Redução da música.** `AudioManager.duck(motivo, quanto)` abaixa a música aos poucos, e `release(motivo)` a devolve.
Cada motivo tem um nome: pedir duas vezes não reduz em dobro, e vale sempre a maior redução. Como não há contagem,
nenhum pedido esquecido se acumula. Desce a 60 dB por segundo e volta a 12. Usam isso a pausa, os avisos importantes e a
voz do mestre, que também abaixa um pouco o ambiente e espera a redução antes de começar:
ver [NARRATION_DESIGN.md](NARRATION_DESIGN.md#música-durante-a-voz). `is_lowering()` diz se a música ou o ambiente, soando,
ainda estão descendo.

## Dados

Cada pasta de `data/audio` é um catálogo, lido pelo mesmo `JsonCatalog` das magias e dos itens. Um erro de escrita é
apontado com o arquivo e o campo.

| Pasta | O que tem |
| --- | --- |
| `sounds` | Cada som: arquivos, canal, volume e limites |
| `sets` | Famílias: que som usar em cada momento de uma arma, magia, criatura, objeto ou piso |
| `tracks` | Faixas, com título, autoria e correção de volume |
| `playlists` | Listas de faixas de cada situação |
| `ambiences` | Camadas contínuas e chamados soltos de cada lugar |
| `scenes` | Que música e que ambiente combinam com lugar, hora e clima |
| `cues` | Que evento toca o quê |

### Um som

```json
{"id": "step_grass", "file": "effects/steps/grass_#.wav", "count": 8, "volume": -12, "pitch": 6, "voices": 3, "gap": 70}
```

| Campo | Significado |
| --- | --- |
| `file` | Caminho em `assets/audio`. `#` é trocado pelo número da variação |
| `count` | Quantas variações há. A mesma nunca toca duas vezes seguidas |
| `channel` | `effects` (padrão), `interface` ou `ambience` |
| `volume` | Em decibéis |
| `pitch` | Quanto o tom varia a cada vez, em porcentagem |
| `voices` | Quantos iguais podem soar juntos |
| `gap` | Milissegundos mínimos entre dois iguais |
| `priority` | `low`, `normal`, `high` ou `top`. Sem lugar, o mais importante toma o do menos importante |
| `group` | Sons do mesmo grupo não se sobrepõem: fica o de maior prioridade |
| `ducks` | Abaixa a música enquanto toca |
| `loop` | Contínuo, para camadas e fontes |

### Uma família

```json
{"id": "spell_fire", "sounds": {"cast": "fire_cast", "fly": "fire_fly", "impact": "fire_hit", "area": "explosion"}}
```

- Uma **magia** nova escolhe a família dentro de `look` (`"sound": "fire"`) e toca sem código.
- Uma **criatura** tem o campo `sounds`, com o nome da família dela (`creature_wolf`): `alert` ao ver o grupo, `attack`,
  `hurt`, `death`, `fall` e, se os passos forem próprios, `step`.
- Uma **arma** usa `weapon_` mais o desenho dela (`art`). Os ataques das criaturas também têm `art`.
- Um **item** usa `item_` mais a categoria, e uma armadura, `armor_` mais o tipo: `use` e `wear`.
- Um **objeto** usa `object_` mais o tipo e a aparência (`object_door_grate`) ou, se não houver, só o tipo.
- Um **piso** é `surface_` mais o nome que a camada do mapa tem no metadado `surface`: `grass`, `earth`, `stone` ou
  `wood`.

Um momento que a família não tem fica em silêncio.

### Uma situação musical

```json
{"id": "village_day", "tracks": ["market_day", "woodland_fantasy"], "pause": [12, 25], "fade": 3000}
```

`pause` é o silêncio entre as faixas, em segundos. `once` toca uma faixa e para. Com `resume`, que é o padrão, a volta
à mesma situação continua a faixa de onde parou.

### Uma cena

```json
{"id": "night_village", "when": {"setting": ["village", "house"], "period": ["night"]}, "music": "village_night"}
```

A lista é lida em ordem. A primeira cena que combina e tem `music` escolhe a música; a primeira que combina e tem
`ambience` escolhe o ambiente. Os valores de `when` são os que a história já publicava: `setting`, `mood` e `period`.
As telas fora da aventura usam os lugares `menu` e `creation`.

## Quem escolhe a música

Da maior para a menor prioridade:

1. Uma passagem curta: a vitória ou a derrota, até o grupo sair do resumo.
2. A luta: a música do encontro ou a de combate comum.
3. O acampamento: a da campanha ou a do jogo.
4. Um pedido da campanha ou do mestre, até o grupo mudar de mapa.
5. A do mapa, na campanha, com as condições dela.
6. A da cena, pelo lugar, pela hora e pelo clima.

**A música não recomeça.** Pedir a situação que já está tocando não faz nada. A loja e a casa usam a mesma lista da
vila, então entrar em uma porta não interrompe a melodia. Depois de uma luta, a da floresta volta de onde parou.

## Ambiente e posição

A câmera é uma só para o grupo, e o ouvido também: ele fica no centro do que a tela mostra. A força de uma fonte
depende da distância até esse ponto, e **não de quantos jogadores estão perto**. Várias fontes iguais, como as pedras
da margem, formam um só som, com a força da mais próxima. Fogo em dobro não fica em dobro.

Os efeitos no mapa vêm um pouco da esquerda ou da direita, conforme o lugar na tela. Em uma caverna, o canal de efeitos
ganha eco (`echo` em `ambiences`).

## Passos

O corpo avisa, por sinal, o quadro em que o pé toca o chão. `WorldSounds` pergunta o piso ao mapa e toca. Com quatro
heróis andando juntos, no máximo três passos soam ao mesmo tempo e nunca dois no mesmo instante.

## Lutas e magias

`BattleSounds` acompanha o palco: o golpe soa no quadro do golpe, o acerto quando chega ao alvo e a ferida quando o
dano aparece. Tudo vem do fato que o motor já calculou:

| Resultado | Som |
| --- | --- |
| Acertou | Impacto da arma |
| Acerto crítico | Impacto, reforço grave e motivo curto da harpa |
| Errou por causa do escudo | Pancada no escudo |
| Errou por causa da armadura | Metal que desvia |
| Errou por muito | Só o movimento da arma |

Uma magia tem até quatro momentos: `cast` no gesto, `fly` no voo, `impact` em cada alvo e `area` quando cobre o chão.

## Memória

- Os efeitos são WAV comprimidos em QOA na importação. Ficam na memória depois do primeiro uso.
- Só a faixa que toca fica na memória, mais a que sai durante uma passagem. A seguinte é aberta em segundo plano.
- Os arquivos das músicas são os originais dos autores, sem nova compressão. O volume é acertado nos dados.

## Como foi escolhido

Só entrou o que é CC0, domínio público, CC-BY ou OGA-BY: licenças que permitem distribuir e vender o jogo, com crédito.
Cada página foi lida para confirmar autoria, licença e origem. Ficaram de fora os recursos com cláusula de
compartilhamento igual, com origem duvidosa ou com termos diferentes entre a página e o arquivo.

**A seleção foi feita por medidas e descrições, não por escuta.** Foram conferidos duração, volume percebido (LUFS),
picos, silêncios, emendas e timbre. Se uma música combina com a cena, só quem ouve pode dizer. Trocar uma faixa é
mudar uma linha em `data/audio/playlists`.

| Conteúdo | Nível de referência |
| --- | --- |
| Música | -20 LUFS |
| Ambiente | Entre -31 e -36 LUFS, na mistura do jogo |
| Golpes e magias | Entre -20 e -24 LUFS, no momento mais forte |
| Passos | Cerca de -36 LUFS |
| Menus | Entre -32 e -36 LUFS |
