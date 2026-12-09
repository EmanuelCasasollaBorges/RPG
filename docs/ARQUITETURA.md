# Arquitetura

RPG 2D medieval, cooperativo local, para até quatro jogadores no mesmo computador.
Este documento define os módulos, o que cabe a cada um e as regras de dependência
entre eles. Mudou a responsabilidade de um módulo? Atualize aqui no mesmo commit.

## Escopo

### Sprint 01: base jogável

| Requisito | Onde fica |
| --- | --- |
| Visão top-down | `characters`, `world` |
| Até quatro jogadores locais | `players` |
| Movimentação independente por controle | `input`, `characters` |
| Câmera compartilhada | `party` |
| Mapa medieval com colisões | `world` |
| Detecção e associação de controles | `players`, `ui/lobby` |
| Menu para iniciar a partida | `ui/main_menu`, `ui/lobby` |

### Sprint 02: criação de personagens e acessibilidade

| Requisito | Onde fica |
| --- | --- |
| Jogar com teclado (WASD ou setas) | `input`, `players` |
| Entrar na sala com Enter | `ui/lobby` |
| Menu de pausa com Esc | `ui/pause_menu` |
| Tela cheia | `settings`, `ui/common` |
| Nome, raça, classe, aparência e atributos | `character_sheet` (regras), `ui/character_creation` (telas) |
| Descrições de raças e classes | `character_sheet/races`, `character_sheet/classes` |
| Visualização prévia | `characters` (`CharacterVisual`) |
| Salvar e selecionar personagens | `character_sheet` (`CharacterStore`) |
| Estética medieval, legível na TV | `ui/ui_theme.tres`, `assets` |

### Sprint 03: mundo interativo e exploração

Dividida em entregas independentes, todas prontas.

- **03.1, central de eventos** (`events`): pronta.
- **03.2, motor de campanhas** (`campaign`): pronta. Lê e confere campanhas, com uma de
  demonstração.
- **03.3, história, NPCs e diálogos** (`story`, `dialogue`, `interaction`,
  `world/entities/npc` e a conversa em `ui/adventure`): pronta.
- **03.4, objetos interativos** (`world/entities/map_object`, `story/object_log` e a leitura em
  `ui/adventure`): pronta.
- **03.5, transição entre mapas e interiores** (`world`, `world/maps` e os avisos em
  `ui/adventure`): pronta.
- **03.6, missões** (`story/quest_log`, `story/quest_goal` e, em `ui/adventure`, o diário, o
  acompanhamento e as notificações): pronta.
- **03.7, mestre automático** (`game_master`, `world/entities/map_region` e a narração em
  `ui/adventure`): pronta.
- **03.8, integração** (`campaigns/missing_villager`): pronta. Campanha de demonstração completa, jogada do
  menu ao final pelos testes, com 1 a 4 jogadores.

| Requisito | Onde fica |
| --- | --- |
| Interação genérica com objetos | `interaction` |
| NPCs e objetos | `world/entities` (presença), `story` (estado) |
| Diálogos condicionais com opções | `dialogue` (regras), `ui/adventure` (tela) |
| Transição entre mapas e interiores | `world` |
| Missões com objetivos e estados | `story` |
| Diário compartilhado | `story` (conteúdo), `ui/adventure` (tela) |
| Mestre automático | `game_master` (contrato e regras), `story` (execução), `ui/adventure` (tela) |
| Eventos centrais | `events` |
| Campanhas em arquivos JSON | `campaign` (leitura), `campaigns` (conteúdo) |
| Taverna, residência, ferraria, loja, floresta, caverna | `world/maps`, `campaigns/missing_villager` |
| Missão do morador desaparecido | `campaigns/missing_villager` |

### Sprint 04: motor de regras

As regras adotadas estão em [RPG_RULES.md](RPG_RULES.md), e o registro de cada etapa, em
[SPRINT_04_PROGRESS.md](SPRINT_04_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Rolagem de dados, com histórico | `dice` |
| Atributos, perícias, proficiências, vida e armadura | `character_sheet` |
| Testes, resistências, disputas, ataques e dano | `rules` |
| Testes pedidos por objetos, conversas e pelo mestre | `campaign` (formato), `story` (estado e consequências) |
| Janela dos dados e histórico no diário | `ui/adventure`, `ui/dice` |

### Sprint 05: combate tático

O projeto está em [COMBAT_DESIGN.md](COMBAT_DESIGN.md), e o registro, em
[SPRINT_05_PROGRESS.md](SPRINT_05_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Turnos, ações, reações, alcance e cobertura | `combat` |
| Inteligência dos inimigos | `combat` (`BattleBrain`) |
| Criaturas | `creatures`, `data/creatures` |
| Grade, animações e câmera no próprio mapa | `world/battle` |
| Ordem, menus, prévias, registro e resumo | `ui/battle` |
| Encontros, saídas sem luta, descansos e recompensas | `campaign` (formato), `story` (estado) |
| Vida do herói durante a partida | `heroes` |
| Dificuldade | `rules/difficulty`, `settings` |
| Créditos e licenças | `ui/credits`, `data/credits.json` |

### Sprint 06: inventário, equipamento e comércio

O projeto está em [INVENTORY_DESIGN.md](INVENTORY_DESIGN.md), e o registro, em
[SPRINT_06_PROGRESS.md](SPRINT_06_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Catálogo, mochila e equipamento | `items`, `data/items` |
| Trocas, uso e divisão do que se acha | `heroes` (`PartyGoods`) |
| Compra e venda | `story` (`Market`) |
| Armas, frascos e poções na luta | `combat` (`Arsenal`, `BattleItems`) |
| Mochila, loja e tesouro | `ui/inventory` |
| Itens, lojas e preços de cada história | `campaign` (formato) |

### Sprint 07: magias, talentos e progressão

O projeto está em [MAGIC_DESIGN.md](MAGIC_DESIGN.md), e o registro, em
[SPRINT_07_PROGRESS.md](SPRINT_07_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Catálogo, espaços, preparo e concentração | `magic`, `data/spells` |
| Talentos de cada classe, por nível | `talents`, `data/classes` |
| Subida de nível, descansos e magias fora da luta | `heroes` (`LevelPlan`, `Hero`, `PartyMagic`) |
| Magias, áreas, zonas e talentos na luta | `combat` |
| Grimório e evolução | `ui/magic` |
| Luz, auras e efeitos no mapa | `world` (`MapMagic`, `effects`) |
| O que cada objeto e conversa faz com uma magia | `campaign` (formato), `story` |

### Sprint 08: descanso, acampamentos e persistência

O projeto está em [SAVE_DESIGN.md](SAVE_DESIGN.md) e [REST_DESIGN.md](REST_DESIGN.md), e o registro, em
[SPRINT_08_PROGRESS.md](SPRINT_08_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Arquivo, cópia de segurança, migração e conferência | `data` (`SafeFile`), `saves` |
| Quando gravar e como retomar | `world` (`SaveKeeper`, `World`) |
| Menus de aventuras, campanhas, personagens e configurações; reunião do grupo | `ui` |
| Herói de quem não veio | `players` (`PlayerSlot.is_absent`), `party` (`Follower`) |
| Escolhas e limites dos descansos | `heroes` (`RestSession`), `story` (`Resting`) |
| Hora e luz | `story` (`Clock`), `world/light` (`DayKeeper`, `MapLight`) |
| Acampamento na tela | `world/camps`, `ui/rest` |
| Acampamentos, hospedagens e noites de cada história | `campaign` (formato) |

### Sprint 09: trilha sonora e imersão sonora

O projeto está em [AUDIO_DESIGN.md](AUDIO_DESIGN.md), e o registro, em [SPRINT_09_PROGRESS.md](SPRINT_09_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Música, ambientes, efeitos, canais e limites | `audio`, `data/audio` |
| Volumes gravados | `settings` (`AudioSettings`) |
| O que a campanha e o mestre querem ouvir | `campaign` (formato), `story` (`Soundscape`) |
| Passos, objetos, golpes e magias | `world/sound`, `world/battle`, `world/effects` |
| Som dos menus e tela de volumes | `ui/common` (`MenuSounds`), `ui/settings` (`SoundMenu`) |
| Músicas e sons, com autoria e licença | `assets/audio` |

### Sprint 10: mestre narrador e cenas

O projeto está em [NARRATION_DESIGN.md](NARRATION_DESIGN.md), e o registro, em
[SPRINT_10_PROGRESS.md](SPRINT_10_PROGRESS.md).

| Requisito | Onde fica |
| --- | --- |
| Fila, prioridades, tempo das frases e música mais baixa | `narration` |
| Voz, tomadas, imagens e encerramento de cada história | `campaign` (formato) |
| Caminhos e arquivos da pasta da campanha | `data` (`ContentFiles`) |
| Cenas, legendas e resumo do fim | `ui/cinematic` |
| Voz das janelas, da faixa, da noite e da luta | `ui/adventure`, `ui/rest`, `ui/battle` |
| O que já foi contado e como a campanha acabou | `story`, `saves` |
| Opções do narrador | `settings` (`NarrationSettings`), `ui/settings` (`NarrationMenu`) |
| Arquivos de voz, feitos antes, fora do jogo | `tools/voice` |
| Ilustrações, montadas com a arte do jogo | `demos/illustrations` |

### Sprint 11: Legends Unwritten, a primeira grande campanha

O registro está em [SPRINT_11_PROGRESS.md](SPRINT_11_PROGRESS.md), e o formato dos pacotes de campanha, em
[CAMPAIGN_ARCHITECTURE.md](CAMPAIGN_ARCHITECTURE.md).

| Requisito | Onde fica |
| --- | --- |
| Mapas que vêm na pasta da campanha, como texto | `campaign` (`MapLayoutSchema`, formato), `world` (`MapBuilder`, `PropCatalog`) |
| Variações de criaturas e criaturas do SRD | `creatures`, `data/creatures` |
| Inimigos que conjuram, rendição | `combat` (`BattleBrain`), `campaign` (formato) |
| Mapa regional e viagens | `campaign` (`RegionSchema`), `story` (`Atlas`), `ui/region` |
| Tutorial contextual e assistência por jogador | `tutorial`, `data/tips`, `ui/tutorial` |
| Armadilhas, dano da história e decisões por voto | `campaign` (formato), `story`, `dialogue`, `ui/adventure` |
| Nome do jogo e heróis guardados no fim | `ui/main_menu`, `ui/cinematic`, `character_sheet` |
| A campanha original | `campaigns/` (ver [SPOILERS](SPOILERS/README.md) antes de abrir) |

Fora do escopo atual: mestre por inteligência artificial e rede.

## Fluxo do jogo

```
                 ┌─ Nova campanha ─▶ Campanhas* ─▶ Sala de jogadores ─▶ Personagens ─┐
Menu principal ──┼─ Continuar ─────────────────┐                                     ├─▶ Aventura
   ▲             └─ Aventuras salvas ──────────┴─▶ Reunião do grupo ─────────────────┘      │
   └────────────────────────────────── pausa: salvar e sair ───────────────────────────────┘
```

1. **Menu principal**: continuar a última aventura, abrir outra, começar uma campanha, ver os personagens,
   ajustar o jogo, ler os créditos ou sair.
2. **Campanhas** (*): só aparece se houver mais de uma instalada.
3. **Sala de jogadores**: cada pessoa ocupa uma das quatro vagas com seu controle. O
   jogador 1 também pode usar teclado e mouse.
4. **Personagens**: todos ao mesmo tempo, cada um no seu painel, criam um personagem ou
   escolhem um já salvo.
5. **Reunião do grupo**: ao continuar uma aventura, cada pessoa assume um dos heróis dela com o aparelho que tiver.
6. **Aventura**: um personagem por herói, no mesmo mapa e na mesma tela.

## Estrutura de pastas

```
assets/               Origem e licenças em CREDITS.md
  audio/              Músicas, ambientes e efeitos
  battle/             Casas, cursor e projéteis
  characters/         Camadas dos personagens e paleta
  creatures/          Criaturas
  fonts/              Fontes livres (licença OFL)
  icons/              Ícones das ações e dos itens
  placeholder/        Imagens provisórias
  ui/                 Molduras, fitas e fundo dos menus
  world/              Terreno, construções, plantas e animais
campaigns/            Campanhas: só dados, sem código (ver CAMPANHAS.md)
data/                 Catálogos do jogo em JSON: classes, magias, criaturas, itens, sons e créditos
demos/                Demonstrações visuais, que o jogo não usa (ver ART_DIRECTION.md)
docs/                 Documentação
src/
  core/               Troca de telas
  events/             Central de eventos
  settings/           Preferências do computador
  audio/              Música, ambientes e efeitos
  narration/          Voz do mestre
  input/              Leitura física de controles e teclado
  dice/               Expressões, sorteio e histórico de rolagens
  character_sheet/    Ficha: raças, classes, atributos, perícias, aparência e gravação
  rules/              Testes, ataques, dano e condições
  data/               Leitura e conferência de JSON, para campanhas e catálogos
  items/              Catálogo de itens, mochila, equipamento, moedas e estoque
  magic/              Catálogo de magias e o que cada herói sabe conjurar
  talents/            Catálogo de talentos e os usos de cada um
  creatures/          Catálogo e desenho das criaturas
  heroes/             O que muda em um herói durante a partida
  combat/             Motor das lutas, sem tela
  players/            Vagas e associação dispositivo ↔ jogador ↔ ficha
  interaction/        Quem pode interagir e com o quê
  characters/         Desenho do personagem e presença no mapa
  party/              Grupo de personagens e câmera compartilhada
  campaign/           Leitura e conferência das campanhas
  saves/              Aventuras gravadas: arquivo, formato e conferência
  story/              Estado da aventura: marcas, missões, diário, hora e descansos
  dialogue/           Andamento de uma conversa
  game_master/        Quem narra e conduz a aventura
  world/              Cena da aventura, mapas, objetos e NPCs
  ui/                 Telas, menus, avisos e tema
tests/                Testes automatizados
tools/                Ferramentas de desenvolvimento, que o Godot ignora
```

Cada cena (`.tscn`) fica ao lado do seu script (`.gd`), dentro do módulo dono.

## Módulos

### `core`: troca de telas

`SceneRouter` (autoload)

- **Faz:** conhece o caminho das telas principais e troca de uma para outra.
- **Não faz:** guardar estado de jogo ou decidir *quando* trocar.

### `events`: central de eventos

`GameEvents` (autoload), `GameEvent` (dados) e `PlainData`

- **Faz:** recebe eventos de qualquer módulo e os entrega a todos, na ordem em que foram
  publicados. `GameEvent.SCHEMA` lista todos os tipos e os dados de cada um.
- **Não faz:** decidir nada. Publicar um evento não garante que alguém reaja.

Há dois grupos de eventos:

| Grupo | Significado | Exemplos |
| --- | --- | --- |
| Fatos | Algo aconteceu | `map_entered`, `object_used`, `quest_completed` |
| Pedidos (`*_requested`) | Alguém quer que algo aconteça | `travel_requested`, `narration_requested` |

Os dados são sempre simples (`PlainData`): textos, números, listas e dicionários, nunca nós
ou objetos. Assim, um evento pode ser comparado com o conteúdo de uma campanha, gravado ou
enviado a um futuro mestre por inteligência artificial.

### `settings`: preferências do computador

`DisplaySettings` (autoload) e `DifficultySetting`

- **Faz:** grava a tela cheia e a dificuldade escolhidas e as reaplica ao abrir o jogo.
- **Não faz:** desenhar as opções. Os menus usam `FullscreenToggle` e `DifficultyToggle`, da `ui`.

`AudioSettings` guarda os volumes, que o `AudioManager` aplica. `NarrationSettings` guarda as escolhas sobre o narrador e as
legendas, que o `NarrationManager` aplica.

### `audio`: música, ambientes e efeitos

`AudioManager` (autoload), `AudioLibrary`, `AudioSchema`, `StreamCache`, `MusicPlayer`, `AmbiencePlayer`,
`SoundPlayer` e `SoundSource` (nó)

- **Faz:** toca o que os outros pedem pelo identificador, acompanha a cena que a história anuncia e cuida de passagens,
  limites, prioridades e volumes. É o único que conhece arquivos de som.
- **Não faz:** decidir um resultado ou mudar a história. Um som que falta vira silêncio e um aviso no registro.

### `narration`: a voz do mestre

`NarrationManager` (autoload), `Speech`, `VoiceBook` e `NarrationSchema`

- **Faz:** acha a gravação de um texto, toca uma por vez, guarda a fila e as prioridades, marca em que frase a fala está e
  pede ao `AudioManager` que abaixe a música, esperando ela abaixar antes da primeira sílaba. Sem gravação, a fala corre
  em silêncio, com o tempo de leitura.
- **Não faz:** escolher o que narrar, mostrar texto, publicar eventos ou conhecer a `Story`. O mestre não o alcança: quem
  mostra o texto na tela é quem pede a voz.

### `input`: leitura dos dispositivos

`InputDevice`, `Gamepad` e `Keyboard` (classes estáticas) e `MenuInput` (nó)

- **Faz:** é o único módulo que conhece botões, eixos e teclas.
  - `InputDevice` identifica dispositivos e dá nome a eles e aos seus botões.
  - `Gamepad` e `Keyboard` convertem o estado físico em vetor de movimento.
  - `MenuInput` converte eventos em comandos de menu (cima, confirmar, voltar…) e
    informa de qual dispositivo veio cada um.
- **Não faz:** saber quem é o jogador.

### `dice`: rolagem de dados

`DiceExpression`, `DiceRequest`, `DiceSource`, `DiceRoller` e `DiceRoll`

- **Faz:** lê expressões como `2d6+2`, sorteia, escolhe os dados que contam, guarda o histórico e publica
  `dice_rolled` com o resultado dado a dado e o personagem responsável.
- **Não faz:** saber o que o resultado significa, nem desenhar.

Cada rolagem é um pedido (`DiceRequest`) com identificador. Repetir o pedido devolve o mesmo `DiceRoll`,
que não pode ser alterado. O acaso vem de um `DiceSource`: com uma semente, a sequência se repete; nos
testes, `LoadedDice` devolve os valores combinados.

### `character_sheet`: ficha do personagem

`CharacterSheet`, `Growth`, `Attributes`, `Skills`, `Progression`, `Armor`, `CharacterAppearance`,
`CharacterRace`, `CharacterClass`, `CharacterCatalog` e `CharacterStore`

- **Faz:** guarda quem o personagem *é* e aplica as regras da ficha: nome válido, valores dos
  atributos, perícias, proficiências, vida máxima, classe de armadura e deslocamento. `CharacterStore`
  grava e lê as fichas no computador.
- **Não faz:** desenhar, ler controles, rolar dados ou saber qual jogador usa a ficha.

Raças e classes são recursos `.tres`: textos, bônus e proficiências mudam no editor, sem programar.
Para criar outra, adicione o arquivo e inclua-o no `CharacterCatalog`.

A ficha guarda só o que foi escolhido ou vivido: valores iniciais, perícias, nível, experiência e vida
atual. O resto é calculado, então não há como gravar uma classe de armadura errada. `Growth` tem as escolhas de
cada nível. Pertence à partida e não é gravada com a ficha.

O nome do arquivo leva a versão do formato (`<id>.v2.json`). Uma ficha antiga é lida como está, e gravá-la
cria o arquivo novo ao lado, sem tocar no original. Um arquivo ilegível é renomeado, nunca substituído.

### `rules`: testes e cálculos

`D20Test`, `D20Result`, `Checks` e `CheckSession`; para o combate, `Attack`, `Weapons`, `Damage`, `Defenses`,
`Conditions`, `Vitality` e `Initiative`; e `Boons`, os bônus e penalidades passageiros

- **Faz:** monta cada d20 a partir da ficha: atributo, perícia, ferramenta, proficiência, vantagens e
  desvantagens, cada parte com o seu motivo. Rola com o `DiceRoller` e compara com a dificuldade. Também dá
  os valores passivos, para quando ninguém rola, e decide testes em grupo e disputas.
- **Não faz:** guardar o que aconteceu, aplicar consequências ou desenhar.

`D20Result` guarda a conta inteira, inclusive as vantagens que se anularam, e não pode ser alterado. A
tela, o histórico e os testes leem dele, sem refazer a conta.

`CheckSession` é um teste em andamento: quem assume, quem ajuda e quem já rolou. Cada jogador só age pelo
próprio personagem, e a primeira rolagem vale.

As classes de combate são só cálculos, sem turnos, mapa ou interface. Servem a personagens e a inimigos sem
ficha. Um ataque completo:

```gdscript
var attack := Attack.with_weapon(sheet, "longsword")
attacker.conditions.affect_attack(attack.test)
target.conditions.affect_attack_against(attack.test, is_near)
var result := attack.roll(roller, id, armor_class, player)
if result.is_success:
	var is_critical := Attack.is_critical(result, target.conditions.is_helpless(is_near))
	target.take([attack.roll_damage(roller, id + "/damage", is_critical, player)])
```

`attacker` e `target` são `Vitality`: a vida e as condições de alguém enquanto o combate durar.

### `data`: leitura de JSON

`JsonFile`, `SchemaReader`, `JsonCatalog`, `SafeFile` e `ContentFiles`

- **Faz:** abre um arquivo com segurança, confere campos e tipos com uma descrição e completa os valores
  padrão. Campanhas e catálogos usam o mesmo leitor. O `ContentFiles` confere os caminhos e abre as imagens e os sons da
  pasta de uma campanha.
- **Não faz:** saber o que os dados significam.

### `items`: catálogo e recipientes

`Item`, `ItemCatalog`, `ItemSchema`, `Inventory`, `Equipment`, `Purse` e `ShopStock`

- **Faz:** lê `data/items` e os itens da campanha aberta. Guarda pilhas, lugares do corpo, moedas e
  estoques, sem deixar nenhum ficar negativo.
- **Não faz:** saber de quem é a mochila, o que um efeito causa ou quanto uma loja cobra.

### `magic`: magias

`Spell`, `SpellCatalog`, `SpellSchema`, `Spellcasting`, `SpellLife` e `SpellTexts`

- **Faz:** lê `data/spells`. `Spellcasting` guarda truques, grimório, magias preparadas, espaços e concentração de
  um herói e diz o que ele pode conjurar. `SpellLife` diz quando cada duração acaba.
- **Não faz:** aplicar efeitos. Na luta, é o `combat`; fora dela, `PartyMagic`.

Uma magia é só dados. Se os efeitos dela já existirem, entra no jogo sem código.

### `talents`: talentos de classe

`Talent`, `TalentCatalog`, `TalentSchema`, `TalentUses` e `TalentHealing`

- **Faz:** lê `data/classes`: o que cada classe ganha em cada nível, as escolhas e os espaços de magia. Conta os
  usos e sabe com que descanso cada um volta.
- **Não faz:** escolher pelo jogador nem agir na luta.

### `creatures`: catálogo de criaturas

`Creature`, `CreatureCatalog`, `CreatureSchema` e `CreatureVisual`

- **Faz:** lê `data/creatures`, confere cada ficha e a desenha. Uma criatura nova é um arquivo JSON e uma
  folha de quadros.
- **Não faz:** decidir como ela luta nem onde aparece.

### `heroes`: o herói durante a partida

`Hero`, `LevelPlan`, `RestSession`, `PartyGoods` e `PartyMagic`

- **`Hero` faz:** guarda o que a aventura muda em um personagem: vida, condições, dados de vida gastos,
  mochila, equipamento, magias, talentos e nível. Aplica os descansos. Trabalha com uma cópia da ficha.
- **`LevelPlan` faz:** monta a subida de um nível, com o que se ganha e o que se escolhe, e só a deixa valer
  completa.
- **`RestSession` faz:** um descanso em andamento: quem já aceitou, os dados de vida que cada um rola e os espaços
  que o mago recupera. Nada acontece antes de todos aceitarem, e cada jogador só mexe no próprio herói.
- **`PartyMagic` faz:** toda conjuração e todo talento fora da luta, entre os heróis: alcance, espaço,
  concentração, ritual e duração.
- **`PartyGoods` faz:** toda operação com itens fora da luta: receber, dar, usar, equipar, dividir e jogar
  fora. Confere antes e muda tudo de uma vez.
- **Não fazem:** gravar no arquivo do personagem.

### `combat`: motor das lutas

`Battle`, `Combatant`, `Strike`, `BattleGrid`, `BattleMoves`, `BattleAttacks`, `BattleActions`,
`BattleEffects`, `Arsenal`, `BattleItems` e `BattleBrain`; para as magias, `BattleMagic`, `BattleSpells`,
`BattleArea`, `BattleZones`, `BattleWeapons` e `MagicBrain`; e `BattleTalents`

- **Faz:** conduz turnos e reações, confere e resolve cada comando e emite o que aconteceu em dados simples.
  `BattleBrain` escolhe os comandos dos inimigos, pela mesma porta dos jogadores. `MagicBrain` faz o mesmo com as
  magias dos heróis, quando os testes jogam sozinhos.
- **Não faz:** desenhar, ler controles ou mudar a história.

### `players`: vagas e associação

`PlayerSlot` (dados) e `PlayerRoster` (autoload)

- **Faz:** mantém as quatro vagas; associa um dispositivo e uma ficha a cada vaga;
  garante que um dispositivo ou uma ficha não sirva a dois jogadores; reage à
  desconexão; avisa mudanças por sinal.
- **Não faz:** desenhar interface ou criar personagens no mapa.

O `PlayerRoster` é autoload porque as associações precisam sobreviver à troca de tela.
Ele opera em duas fases:

| Situação | Sala (aberta) | Personagens e aventura (travada) |
| --- | --- | --- |
| Controle livre pede vaga | Ocupa a primeira vaga livre | Assume a primeira vaga sem controle |
| Teclado pede vaga | Ocupa a vaga 1 | Assume a vaga 1, se ela estiver sem controle |
| Controle desconecta | A vaga é liberada | A vaga e a ficha são mantidas |

Com a lista travada, a retomada sempre exige apertar um botão. O Godot reaproveita
números de dispositivo; associar automaticamente poderia entregar o personagem à pessoa
errada.

### `interaction`: interação genérica

`Interactable` e `Interactor` (nós)

- **`Interactable` faz:** marca algo como utilizável, com um verbo e um nome ("Abrir",
  "Baú"). Avisa por sinal quem o usou.
- **`Interactor` faz:** escolhe, para um jogador, o alvo mais próximo à sua frente e o
  aciona quando ele aperta o botão.
- **Não fazem:** saber o que acontece depois. Isso é de quem usa o `Interactable`.

### `characters`: o personagem visível

`CharacterVisual` e `PlayerCharacter` (cenas) e `NameLabel` (nó)

- **`CharacterVisual` faz:** desenha uma ficha, com caminhada e repouso. É o mesmo desenho na
  prévia, no mapa e no retrato da conversa.
- **`PlayerCharacter` faz:** move o corpo com colisão conforme a vaga, ou conforme `Follower`, se o jogador não
  veio; mostra o nome e a cor do jogador.
- **`NameLabel` faz:** mantém o nome do mesmo tamanho na tela, seja qual for o zoom.
- **Não fazem:** conhecer outros personagens ou o mapa.

As camadas são folhas de 11×4 quadros de 64 pixels: parado, 8 passos e 2 de repouso, para cima,
esquerda, baixo e direita. As poses sentadas, em `characters/rest`, têm 3 colunas e nenhuma arma. Cada classe, raça, penteado ou barba é um bloco de 256 pixels de altura,
na ordem de `sprite_row` ou da opção. Pele, cabelo e roupa guardam só o número do tom, e
`palette.png` tem uma linha de seis tons por cor. Uma cor nova é uma linha na paleta e um nome em
`CharacterAppearance`, sempre no fim da lista da opção; as linhas seguintes da paleta mudam de
lugar, então atualize também `CharacterVisual`.

### `party`: grupo e câmera

`Party` (nó)

- **Faz:** cria um personagem por vaga ocupada; coloca cada um no seu ponto de uma entrada; informa a área ocupada pelo grupo;
  impede que o grupo se espalhe além do que a câmera consegue mostrar.
- **Não faz:** ler controles ou mover personagens.

`PartyCamera` (nó)

- **Faz:** segue o centro do grupo ou de um acampamento, escolhe entre o zoom de perto e o afastado para enquadrar
  todos, na parte da tela que a janela aberta deixar livre, e respeita os limites do mapa. Um mapa menor do que a tela fica no centro, tão perto quanto
  couber inteiro.
- **Não faz:** alterar a posição dos personagens.

### `campaign`: leitura e conferência das campanhas

`Campaign`, `Quest` e `Dialogue` (dados), `CampaignLoader`, `CampaignSchema`,
`CampaignReader`, `CampaignValidator` e `CampaignReach`

- **Faz:** lê uma pasta de arquivos JSON e confere tudo antes de a aventura começar:
  campos, tipos e referências entre arquivos. Com qualquer problema, a campanha é
  recusada com a lista do que corrigir.
- **Não faz:** guardar progresso, publicar eventos ou reagir a eles.

```
CampaignLoader          Abre os arquivos e junta os elementos por identificador
├─ CampaignReader       Confere a forma de cada elemento e completa os valores padrão
│  └─ CampaignSchema    Contrato: campos, tipos e padrões, sem lógica
└─ CampaignValidator    Confere as ligações: referências, marcas, falas, objetivos, testes
   └─ CampaignReach     Percorre a história para achar onde uma falha nos dados a encerraria
```

A definição e o estado da partida ficam separados. `Campaign` é o livro: somente leitura,
igual para todas as partidas. O que muda enquanto se joga pertencerá ao módulo `story`, que
guardará apenas identificadores e estados, nunca cópias do conteúdo.

Os eventos que uma campanha espera são conferidos com `GameEvent.SCHEMA` e comparados com
`GameEvent.matches()`. Um tipo de evento novo fica disponível às campanhas sem mudar este
módulo. O formato está em [CAMPANHAS.md](CAMPANHAS.md).

### `saves`: aventuras gravadas

`SavedAdventure` (dados), `SaveStore`, `SaveFormat`, `SaveChecker`, `AdventureGate` e `NextAdventure`

- **`SaveStore` faz:** lê, grava, duplica e apaga os arquivos, com a cópia anterior ao lado. O `SafeFile`, de
  `data`, garante que sempre exista um inteiro.
- **`SaveFormat` faz:** traduz a aventura para texto e de volta, conferindo cada campo e trazendo formatos antigos.
- **`SaveChecker` faz:** compara o que foi gravado com a campanha instalada.
- **`AdventureGate` faz:** diz se uma aventura gravada pode abrir agora e, se não, por quê.
- **`NextAdventure` faz:** guarda, entre as telas, o que a cena da aventura vai abrir.
- **Não fazem:** decidir quando gravar. Isso é do `SaveKeeper`, em `world`.

### `story`: estado da aventura

`Story` (nó), `QuestLog`, `QuestGoal`, `ObjectLog`, `CheckLog`, `Market`, `Clock` e `Resting`

- **`Story` faz:** guarda o que o grupo já viveu: marcas (`flags`), decisões, missões, objetos usados,
  recompensas e diário. Responde se uma lista de condições é verdadeira, aplica listas de
  efeitos, decide o que acontece ao usar um objeto, conta narrações sem repetir as únicas e conclui os
  objetivos que esperavam por um evento. Publica cada mudança.
- **`QuestLog` e `ObjectLog` fazem:** as regras de andamento das missões e dos objetos, sem
  publicar nada.
- **`CheckLog` faz:** diz quem pode tentar cada teste, monta as `CheckSession` com as fichas e as regras da
  campanha e guarda os resultados.
- **`Market` faz:** calcula preços, compra, vende e repõe o estoque das lojas.
- **`Clock` faz:** conta os minutos da aventura e diz o dia, a hora e a parte do dia.
- **`Resting` faz:** diz onde e quando o grupo pode descansar, cobra, alimenta, passa o tempo, escolhe o que acontece
  na noite e entrega a `RestSession`. Pagar e recuperar acontecem juntos ou não acontecem.
- **Com magias:** decide o que acontece quando alguém conjura em um objeto, pelo que a campanha escreveu nele e
  por poucas regras gerais, e guarda cada reação já vista.
- **`QuestGoal` faz:** diz se a meta de um objetivo foi alcançada, olhando o estado da história.
- **Não fazem:** desenhar ou ler a campanha do disco.

Um teste passa pela `Story` três vezes. `request_check()` confere se ele cabe e publica o pedido;
`open_check()` confere de novo, quando chega a vez dele, e entrega a `CheckSession`; `close_check()` lê o
resultado que a própria sessão calculou, guarda-o, publica `check_resolved` e aplica os efeitos. Nenhuma
das três recebe um resultado.

Condições e efeitos são a linguagem comum de diálogos, objetos, missões e narrações. Um
efeito novo é programado em um só lugar e passa a valer para todos.

### `dialogue`: andamento de uma conversa

`DialogueRunner`

- **Faz:** percorre um diálogo: escolhe o começo conforme as condições, oferece só as
  respostas permitidas a quem está falando, aplica os efeitos da escolha e publica cada
  passo.
- **Não faz:** desenhar a conversa nem dividi-la em páginas.

Uma resposta com teste deixa a conversa esperando. Quando a janela dos dados fecha, `resume()` segue para
a fala do sucesso ou da falha, conforme a `Story`.

### `game_master`: quem conduz a aventura

`GameMaster` (contrato), `MasterDesk` e `ScriptedGameMaster`

- **`GameMaster` é o contrato do mestre:** recebe todos os eventos em `observe()` e tem uma só porta para
  o jogo, a `desk`.
- **`MasterDesk` faz:** mostra ao mestre a campanha, somente leitura, e um retrato da partida em dados
  simples. Confere tudo o que ele pede e entrega à `Story`:
  - `tell()` conta uma narração da campanha, se for a hora e ela não tiver sido contada;
  - `request_encounter()` pede um encontro da campanha, com as mesmas regras;
  - `request_check()` pede um teste da campanha. O resultado chega como evento, igual para todos;
  - `advise_rest()`, `allow_rest()` e `request_night()` cuidam dos descansos, dentro do que a campanha escreveu;
  - `request_save()` pede para guardar o momento, assim que for seguro;
  - `act()` aplica efeitos criados pelo mestre, no formato das campanhas. São conferidos como se
    estivessem nela, e com um só problema nada é aplicado.
- **`ScriptedGameMaster` faz:** a cada evento, conta as narrações e pede os encontros e os testes que a
  campanha escreveu para ele, na ordem que ela mandar. Escolhe o acontecimento de cada noite e lembra o grupo
  cansado de descansar. O que ele precisa lembrar vai para o salvamento, com `save_state()` e `load_state()`.
- **Não fazem:** alterar a `Story`, o mapa ou a interface. Decidir pelo grupo, concluir objetivos e dar
  recompensas não estão entre os efeitos que `act()` aceita. Os que são consequência de um teste também
  não: só o resultado dos dados os aplica.

```
eventos ─▶ GameMaster.observe ─▶ MasterDesk ─ confere ─▶ Story ─▶ narration_requested ─▶ AdventureUi
                                                           └────▶ demais eventos ─────▶ World
```

Trocar de mestre é trocar o script do nó `GameMaster` na cena `World`. Um mestre por inteligência
artificial estende `GameMaster`, envia `desk.get_snapshot()` e responde quando puder, com `desk.act()`: a
conferência ocorre na chegada do pedido, então uma resposta atrasada não quebra nada. A lista de problemas
devolvida serve para ele se corrigir.

### `world`: aventura, mapas e objetos

`World` (cena), `GameMap` (script base dos mapas) e `MapEntity` (base dos objetos)

- **`World` faz:** monta a aventura ligando campanha, história, mestre, mapa, grupo,
  câmera e interface, e leva o grupo de um mapa a outro. É o único lugar que conhece todas
  essas peças.
- **`GroupExit` faz:** reúne o grupo em uma saída e avisa quando todos chegaram. Atende um pedido
  de cada vez.
- **`GameMap` faz:** informa os limites do mapa, as entradas e os pontos onde a campanha
  coloca coisas.
- **`MapEntity` faz:** põe no mapa o que a campanha descreve. `Npc` pede uma conversa;
  `MapObject`, um só para todos os tipos de objeto, avisa a `Story` de que foi usado e mostra o
  estado que ela guarda; `MapRegion` avisa que o grupo chegou a uma área.
- **`ObjectLook` faz:** a aparência de um objeto: desenho de cada estado, corpo, luz e brilho.
- **`SaveKeeper` faz:** grava a aventura, sozinho ou a pedido, só com o grupo em repouso.
- **`DayKeeper` faz:** passa o tempo enquanto o grupo explora e leva a hora à luz do mapa.
- **`CampKeeper` e `CampSite` fazem:** a cena do acampamento, que fica no lugar do mapa até o grupo levantar: fogo,
  barracas com a cor de cada jogador e heróis sentados. Um cenário novo é uma cena em `world/camps`.
- **`MapMagic` faz:** mostra a luz que cada um leva, as auras e as magias no mapa. `SpellReach` diz que objetos
  uma magia alcança.
- **Não fazem:** regras de movimento, de câmera ou de associação.

O mapa é só o cenário; quem o povoa é a campanha. Um mapa novo é uma cena em `world/maps`
com `GameMap` na raiz e:

- as camadas `Ground`, com o chão, e `Obstacles`, invisível, com a colisão do terreno;
- `Props` e `Plants`: cenas de `world/props` e plantas, ordenadas com os personagens pela altura na
  tela;
- `Light` (`MapLight`): a hora do dia, um interior ou uma caverna, o que define a cor do ambiente, as
  sombras e as luzes. No escuro, cada personagem carrega uma luz;
- `Entries`: cada filho é uma entrada, com quatro marcadores, um por jogador;
- `Spots`: marcadores com os nomes usados pela campanha.

A raiz de um objeto do cenário é o próprio sprite, com a origem na base. No grupo `casts_shadow`,
ele ganha uma sombra, criada por `CastShadows` ao abrir o mapa. Uma luz é uma cena `Lamp`.

Uma aparência nova para um objeto é só uma cena em `world/entities/looks` com `ObjectLook` na raiz,
chamada `<tipo>_<nome>.tscn`: a campanha a escolhe com `"look": "<nome>"`. Um tipo novo entra em
`CampaignSchema.ENTITIES` e `OBJECT_STATES`, com as regras de uso na `Story`.

#### `world/battle`: a luta no mapa

- **`EncounterKeeper` faz:** mostra quem espera o grupo, abre a luta quando a história pede, guarda o ponto de
  retorno e devolve o resultado à `Story`.
- **`BattleGround` faz:** transforma as colisões do mapa nas casas da arena.
- **`BattleStage` faz:** pede um comando a quem está na vez e mostra cada fato do motor, na ordem.
- **`BattleMagicView` faz:** as magias da luta: projéteis, áreas, zonas e auras.
- **`Fighter`, `TacticalGrid` e `Projectile` fazem:** os corpos, a grade e o que voa.
- **Não fazem:** regra nenhuma. Uma animação pulada não muda o resultado.

```
Story ─ encounter_started ─▶ EncounterKeeper ─▶ BattleStage ◀─ fatos ─ Battle
  ▲                               │                 │  ▲                 ▲
  └──────── resultado ────────────┘                 ▼  └─ comando ─▶ execute
                                                BattleHud
```

### `ui`: telas, menus e avisos

| Parte | Papel |
| --- | --- |
| `main_menu` | Tela inicial |
| `saves`, `gathering` | Aventuras salvas e reunião do grupo |
| `campaigns`, `characters`, `settings` | Campanhas instaladas, personagens salvos e configurações |
| `lobby` | Sala de jogadores |
| `character_creation` | Criação e seleção de personagens |
| `pause_menu` | Pausa durante a aventura |
| `credits` | Atribuição das regras, autores e licenças |
| `inventory` | Mochila, loja e divisão do tesouro |
| `magic` | Grimório e subida de nível |
| `rest` | Acampamento, hospedagem e descanso |
| `battle` | Ordem, comandos, prévias, rolagens, registro e resumo de uma luta |
| `adventure` | Conversa, leitura, testes, diário, narração, acompanhamento das missões, notificações e avisos |
| `cinematic` | Cenas com ilustrações, legendas e resumo do fim da campanha |
| `dice` | Dados animados |
| `controller_notice` | Aviso de jogador sem controle |
| `common` | Peças usadas por mais de uma tela |
| `ui_theme.tres` | Fontes, cores e molduras |
| `ui_theme_large.tres` | Letras e seleção maiores para a conversa e os painéis de herói com um ou dois jogadores |

- **Faz:** exibe o estado dos outros módulos e transforma comandos em pedidos a eles.
- **Não faz:** guardar associações nem decidir regras. Custo de atributo, nome válido e
  ficha em uso são perguntas para `character_sheet` e `players`.

A criação de personagens tem três níveis:

```
CharacterCreation   Tela: entrega cada comando ao painel do jogador certo
└─ CreationPanel    Um por jogador: controla a ordem das etapas e a prévia
   └─ CreationStep  Uma etapa: nome, raça, classe, aparência, atributos…
```

Uma etapa nova é um script que estende `CreationStep`, incluído na lista do
`CreationPanel`.

Durante a aventura, `AdventureUi` garante que só uma janela fique aberta por vez e avisa o
`World`, que para o grupo. O que chega nesse meio-tempo espera a vez, na ordem; só os pedidos de
conversa e de diário são descartados, porque não fariam sentido minutos depois. A exceção é o teste pedido
por uma resposta: ele passa na frente, e a conversa espera escondida. O acampamento também espera, por baixo da
mochila, do grimório, do diário e do próprio descanso. Toda janela estende
`AdventureWindow`, que cuida de quem comanda, da pausa e do controle perdido.

Uma narração vira faixa, janela ou cena conforme a campanha a escreveu. As três pedem a mesma voz, e a história não sabe
qual foi usada:

```
Story ─▶ narration_requested ─▶ AdventureUi ─▶ NarrationBanner, NarrationWindow ou CinematicWindow
                                                  │ prepare, resume, stop          ▲ frase atual
                                                  └──▶ NarrationManager ─▶ Speech ─┘
```

Do botão à resposta, cada módulo conhece só o vizinho:

```
Interactor ─▶ Interactable ─▶ Npc ─▶ evento dialogue_requested ─▶ AdventureUi
                                                                      │
Story ◀─ condições e efeitos ─ DialogueRunner ◀─ escolha ─ DialogueBox ◀┘
```

Com um objeto, quem decide é a história, e o mapa só mostra o resultado:

```
Interactor ─▶ Interactable ─▶ MapObject ─▶ Story.use_object
                                  ▲             │
                                  └─ eventos ◀──┴─▶ reading_requested ─▶ AdventureUi
```

Uma passagem só acontece depois que o grupo se reúne:

```
MapObject ─▶ Story.use_object ─▶ exit_requested ─▶ World ─▶ GroupExit ─▶ todos perto ─▶ viagem
Story.apply (efeito travel) ───▶ travel_requested ─▶ World ─▶ janelas fechadas ──────▶ viagem
```

O dado na tela nunca decide. A `CheckWindow` pede a rolagem à `CheckSession`, recebe o resultado pronto e
manda o `DieView` parar nele:

```
CheckWindow ─ roll ─▶ CheckSession ─▶ D20Test ─▶ DiceRoller
     │                     │
     └─ play ◀─ D20Result ─┘─▶ CheckCard ─▶ DieView (roda e para no número que já saiu)
```

O `DieView` é um sólido de verdade, montado pela geometria de cada dado e desenhado em baixa resolução, com
poucos tons por face, para combinar com os personagens. O giro usa outro acaso, que não mexe no das regras.

Um descanso também separa quem pede, quem decide e quem mostra:

```
MapObject ─▶ Story.use_object ─▶ camp_requested ─▶ World ─▶ CampKeeper (cena) e CampWindow (ações)
Story.apply (open_inn) ────────▶ inn_requested ──▶ AdventureUi ─────────▶ CampWindow
CampWindow ─▶ Resting.open ─▶ RestSession ◀─ escolhas ─ RestWindow
                  └─ todos aceitam ─▶ paga, come, recupera, passa o tempo ─▶ heroes_rested
```

Na viagem, o `World` para o grupo, segura as janelas, escurece a tela, troca o mapa e recoloca os
mesmos personagens. Os objetos são recriados a partir do estado guardado na `Story`, e
`map_entered` avisa os demais. Pedidos que chegam no meio de uma viagem são ignorados.

## Regras de dependência

```
world ───────────▶ todos
ui ──────────────▶ todos, menos world e game_master
game_master ─────▶ story, campaign
narration ───────▶ audio, settings, data
dialogue ────────▶ story, campaign
saves ───────────▶ campaign, character_sheet, data, heroes, items, magic, talents, rules
story ───────────▶ campaign, rules, dice, character_sheet, heroes, items, magic
campaign ────────▶ rules, character_sheet, data, creatures, heroes, items, magic, audio, narration
combat ──────────▶ rules, dice, creatures, character_sheet, items, magic, talents
heroes ──────────▶ rules, dice, character_sheet, items, magic, talents
magic ───────────▶ talents, rules, data, dice, character_sheet, items
talents ─────────▶ rules, data, dice, character_sheet
creatures ───────▶ data, rules, characters
audio ───────────▶ settings, data
settings ────────▶ rules
data ────────────▶ dice
rules ───────────▶ dice, data, character_sheet, items
character_sheet ─▶ items
items ───────────▶ data
party ───────────▶ characters, players
characters ──────▶ interaction, players, character_sheet
interaction ─────▶ players
players ─────────▶ input, character_sheet
events, core, input, dice ▶ (nenhum módulo)
```

- Dependências seguem apenas o sentido das setas. Todos podem usar `events`.
- `items` usa de `rules` e `character_sheet` só listas constantes: tipos de dano, condições, atributos e
  classes.
- `campaign` usa de `narration` só o `NarrationSchema`, e de `audio`, os nomes do catálogo.
- `campaign` não usa o código de `world`, mas consulta as cenas de `world/maps` para saber
  se as entradas e os pontos citados existem.
- Quem está embaixo avisa quem está em cima por **sinais** ou **eventos**, nunca por
  chamada direta. Sinal quando o interesse é de quem criou o nó; evento quando pode
  interessar a qualquer módulo.
- Autoload só para o que precisa sobreviver à troca de tela ou ser alcançado por todos.
  Hoje são seis: `SceneRouter`, `GameEvents`, `DisplaySettings`, `PlayerRoster`, `AudioManager` e `NarrationManager`. O
  estado da aventura *não* é autoload: nasce e termina com a cena `World`.

## Decisões

**Leitura direta por dispositivo, em vez de ações do Input Map.** O Input Map exigiria
copiar cada ação para cada jogador (`p1_esquerda`, `p2_esquerda`…). Ler pelo número do
dispositivo mantém um mapeamento só. As ações `ui_*` continuam valendo no menu principal
e na pausa, que qualquer jogador pode operar.

**Comandos próprios na criação de personagens, em vez do foco do Godot.** O Godot tem um
único foco por janela, e aqui quatro pessoas navegam ao mesmo tempo. Cada painel guarda
o próprio cursor e recebe comandos do `MenuInput`. A exceção é o campo de nome do
jogador 1, que usa o foco para aceitar digitação com acentos.

**Teclado e mouse são sempre do jogador 1.** Valem mesmo que ele esteja com um controle,
o que facilita digitar o nome. Se alguém apertar Enter na sala quando a vaga 1 já é de um
controle, o teclado fica com a vaga 1 e o controle passa para a próxima livre. Assim, uma
pessoa no teclado e outra no controle jogam juntas, em qualquer ordem de entrada.

**Conjunto padrão ou compra de pontos.** O conjunto padrão é também uma compra válida de 27 pontos,
então a ficha não guarda o método. O bônus da raça é somado depois. Só a base é gravada, então ajustar o
bônus de uma raça vale também para personagens já salvos.

**Um arquivo JSON por personagem**, em `user://characters`. Um arquivo danificado é
ignorado sem afetar os demais. Cada versão do formato tem o seu arquivo, e a antiga fica como cópia de
segurança.

**Campanhas são dados, não cenas nem scripts.** Arquivos `.tres` e `.tscn` podem carregar
código; JSON, não. Uma campanha baixada poderá no máximo contar uma história ruim. Pelo
mesmo motivo, ela escolhe mapas pelo nome, entre os que vêm com o jogo.

**Campanha com problema não abre.** Nada é ignorado nem corrigido em silêncio: um diálogo
quebrado descoberto no meio da aventura estragaria a noite do grupo. Por isso também são
recusadas marcas que ninguém cria, falas inalcançáveis e objetivos que nada conclui.

**O grupo viaja junto, e só depois de se reunir.** Com uma só tela, o grupo não pode estar em dois
mapas. Quem usa uma porta ou pisa em uma saída chama os outros; a viagem espera todos chegarem
perto, e um aviso diz quem falta. Assim ninguém arrasta o grupo sem querer, e ninguém precisa
confirmar. Se quem chamou se afasta, o pedido é cancelado. Um personagem sem controle não segura o
grupo: é levado junto.

**Quem começou a conversa responde.** Todos leem, mas só essa pessoa escolhe, e é a ficha
dela que abre opções especiais. Se o controle dela cair, a conversa espera um controle livre
assumir a vaga, como acontece no mapa; os outros jogadores não respondem no lugar.

**Fala longa vira páginas, em vez de letra menor.** São até três linhas por vez, de
preferência terminando em fim de frase, com as respostas na última página. O formato das
campanhas limita a quantidade e o tamanho das respostas, para a janela sempre caber na tela.

**Trancado não é um estado guardado.** É calculado das condições de `locked`, para a tranca e a
história nunca discordarem. Elas podem citar a ficha de quem tenta. Passar no teste da tranca não muda
as condições: o resultado guardado basta para ela deixar de valer.

**A aventura gravada tem os próprios heróis.** Ela leva uma cópia de cada ficha e nunca escreve nos arquivos dos
personagens. O mesmo herói pode viver duas aventuras, e apagar um personagem não quebra nenhuma.

**Um ponto de retomada por aventura.** Não há vagas para escolher nem ordem para lembrar: continuar é sempre do
último momento seguro. Quem quiser guardar um duplica a aventura.

**Quem não veio continua no grupo.** O herói segue os outros, luta sob o comando de quem está e recebe tudo, mas só
o dono escolhe a evolução dele. Faltar a uma noite de jogo não pode custar o personagem.

**O relógio não cobra nada.** O tempo muda a luz e o que se conta, e serve de limite aos descansos. Nenhuma missão
tem prazo, a menos que a campanha escreva um.

**A noite acaba sempre de manhã.** Um descanso longo de 8 horas começado ao meio-dia terminaria à noite, e o grupo
passaria a viver trocado. Assim, dormir é também virar o dia.

**Os limites dos descansos são de conta, não de confiança.** Uma noite por dia, duas pausas curtas entre elas, e
comida ou ouro a cada uma. Quem espera o tempo passar pode dormir de novo, mas gasta o que leva.

**Uma falha nos dados não encerra a campanha.** Quem confere é o programa, ao abrir a campanha, e não só
o autor: ele percorre a história com todos os testes falhando e recusa a que ficar sem saída. Na dúvida,
a análise supõe que dá para seguir, então um beco bem escondido ainda pode passar.

**O mestre pede, as regras calculam, a história aplica.** São três módulos, e nenhum faz o trabalho do
outro. Um futuro mestre por inteligência artificial não terá como escolher quem passa.

**O combate acontece no próprio mapa.** Sem outra cena, o grupo luta onde estava, e o cenário vira cobertura.
A grade sai das colisões que o mapa já tem, então um mapa novo serve para lutar sem preparo.

**O motor resolve tudo antes de a tela mostrar.** Uma luta inteira roda em um teste sem janela, e nenhuma
animação pode mudar um resultado.

**Magias são dados, e o motor só conhece efeitos.** Cura, dano, condição, zona e os outros efeitos são
programados uma vez. Quem quiser uma magia nova escreve um arquivo, inclusive o que se vê na tela.

**Um bônus passageiro tem um só lugar.** `vitality.boons` guarda cada um com a origem, na luta e fora dela. Acabar
uma magia é apagar o que veio dela.

**Subir de nível é uma escolha de cada um, na aventura.** As escolhas do nível 1 também: os personagens gravados
antes não mudam de formato, e quem só quer jogar confirma a sugestão.

**Magia abre caminhos, mas nenhum é só dela.** Um grupo pode não ter quem conjure. Ao abrir a campanha, o
programa recusa uma missão principal que dependa de uma magia.

**O conteúdo é entregue no uso, não na animação.** A `Story` marca o objeto como usado antes de
aplicar os efeitos. Se dois jogadores abrirem um baú no mesmo quadro, só o primeiro recebe.

**Bloqueada e disponível não são estados guardados.** Como a tranca, são calculados das condições de
`requires`. Guardados, só os estados que não voltam atrás: em andamento, concluída e fracassada.

**Metas olham o estado, não o evento.** Um objetivo com `goal` é conferido a cada fato novo. Assim,
abrir o baú antes de receber a missão não a deixa impossível. A exceção é a conversa, que precisa ser
nova: voltar a um NPC não pode valer na mesma conversa que deu a missão.

**O diário é de todos.** Qualquer jogador folheia e fecha, ao contrário das outras janelas, em que só
quem abriu comanda.

**NPCs são sólidos, jogadores não.** Um NPC não sai do lugar, e quem desenha o mapa escolhe
pontos que não atrapalham a passagem.

**Presença acompanha a história.** As condições de um NPC ou objeto são conferidas a cada fato, para o
mestre poder trazer alguém sem o grupo sair do mapa. A troca é aos poucos e só com o grupo livre: ninguém
some no meio de uma conversa.

**Três formas de narrar.** Os grandes momentos são cenas (`shots`); o que o grupo não pode perder para a aventura em uma
janela (`wait`); o resto passa em uma faixa, que espera se uma janela abrir e é descartada se o grupo já estiver em outro mapa. Uma página nova da janela ignora os botões por um
instante, porque ela pode surgir no meio de um toque e quatro pessoas podem confirmar juntas.

**Regras do mestre na campanha.** Uma narração sem texto é uma regra pura, de evento, condição e efeitos.
Não há outra linguagem de regras.

**A história diz a cena, e o áudio escolhe a faixa.** `soundscape_changed` leva o lugar, a hora, o clima e o que a
campanha ou o mestre pediram. Nenhum módulo de regras conhece o áudio.

**A voz vem pronta e é achada pelo texto.** Gerar a fala durante o jogo pediria internet ou um programa pesado no
computador de quem joga. O índice usa a soma do texto, e não um nome: uma gravação desatualizada não é achada, em vez de
dizer outra coisa.

**A voz não muda a história.** Ela não publica eventos. Se uma campanha pudesse reagir ao fim de uma fala, o rumo
dependeria de o computador ter a gravação. Os fatos são `narration_started` e `narration_ended`, do texto, que sempre
acontecem.

**A música baixa é calculada, não lembrada.** A cada quadro, a redução sai da fala que está no ar. Nenhuma interrupção a
deixa presa.

**Uma cena é uma narração.** O texto dela é o das tomadas. Diário, salvamento, mestre e campanhas antigas não precisaram
mudar.

**Um som por comando, no menu.** Quem muda algo na tela avisa, e só então o comando soa. Um botão que não faz nada, ou
o de quem não está na vez, fica em silêncio, o que também informa.

**Cor do jogador separada da aparência.** A roupa é escolha do personagem; quem identifica
o jogador no mapa é o anel no chão e a cor do nome.

**Grupo limitado à tela, em vez de tela dividida.** Ao atingir a distância máxima, o
personagem para de se afastar, mas ninguém é puxado ou teletransportado. Consequência:
um personagem cujo controle caiu segura o grupo até alguém assumi-lo. O de quem nem veio segue os outros.

**Personagens não colidem entre si.** Evita que um jogador bloqueie portas e pontes.

**Mapa em `TileMapLayer`.** O terreno, com tiles de 64 pixels ao ar livre e 32 nos interiores, pode ser editado visualmente no
Godot. A colisão fica em uma camada própria, para a arte mudar sem mexer por onde se anda.

**Camadas do personagem reunidas uma vez.** Elas são desenhadas fora da tela quando a ficha muda, e o
mapa mostra um só sprite. Isso permite o contorno em volta do conjunto e evita redesenhar onze camadas
por personagem a cada quadro.

**Zoom em dois degraus, em vez de contínuo.** De perto, cada pixel da arte ocupa um número inteiro de
pixels da tela. O zoom afastado mostra sempre 1280×720 do mapa, para o grupo poder se separar; em
1080p, nele, os pixels ficam levemente irregulares.

### Interface para televisão

A interface é desenhada em 1280×720 e ampliada para a tela. Nessa medida:

- nenhum texto tem menos de 18 pixels (27 em uma TV Full HD), inclusive os nomes no mapa;
- nada importante fica a menos de 48 pixels das laterais ou 28 do topo e da base, porque
  algumas TVs cortam as bordas;
- o item selecionado muda de fundo *e* ganha um marcador, sem depender só da cor;
- os botões disponíveis aparecem sempre na tela, com o nome usado no dispositivo.

### Camadas de física

| Camada | Nome | Uso |
| --- | --- | --- |
| 1 | `world` | Paredes, água, árvores e construções |
| 2 | `characters` | Personagens (colidem só com `world`) |
| 3 | `interactables` | Áreas de interação |

## Convenções

- Código em inglês, seguindo a API do Godot; comentários, interface e documentação em
  português.
- GDScript com tipos explícitos.
- Arquivos em `snake_case`, classes em `PascalCase`.
- Arquivos `.uid` e `.import` são versionados; a pasta `.godot/` não.

## Evolução prevista

Nada abaixo existe ainda. A tabela registra onde cada parte deve se encaixar, para que
a estrutura atual não precise ser refeita.

| Futuro | Encaixe |
| --- | --- |
| Mestre por inteligência artificial | Classe que estende `GameMaster` e age pela `MasterDesk` |
| Níveis 6 a 20 | Arquivos em `data/classes` e `data/spells`, e os efeitos que faltarem |
| Inimigos que conjuram | `Combatant` e `MagicBrain` já aceitam magias; faltam as das criaturas, em `data/creatures` |
| Jogo em rede | Outro tipo de dispositivo em `input`. As rolagens já têm identificador, e os resultados são dados simples, fáceis de enviar |
| Os mesmos heróis em outra campanha | `Story.get_chronicle()` já entrega decisões, missões e fichas do fim, em dados simples |
| Campanhas em outros idiomas | `language`, na campanha, e uma pasta de voz por idioma |
