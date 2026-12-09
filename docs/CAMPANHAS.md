# Formato das campanhas

Uma campanha é uma pasta de arquivos JSON, sem código. Pode ficar em qualquer lugar do
computador; as que vêm com o jogo ficam em `campaigns/`. A referência exata do formato é
`src/campaign/campaign_schema.gd`.

**Situação atual:** tudo o que está abaixo funciona. A campanha de demonstração tem a voz do mestre em todas as 53
falas.

## Pasta

```
minha_campanha/
  campaign.json     Obrigatório
  maps/             Lugares e o que há neles
  npcs/             Personagens do mestre
  dialogues/        Conversas
  quests/           Missões
  encounters/       Encontros com inimigos
  narrations/       Eventos narrativos
  checks/           Testes resolvidos nos dados
  items/            Itens que só existem nesta história
  shops/            Lojas
  camps/            Acampamentos
  inns/             Hospedagens
  images/           Ilustrações das cenas. O nome da pasta é livre
  voice/            Voz do mestre, feita pelo gerador
```

Cada arquivo das subpastas traz um elemento `{ }` ou uma lista deles `[ ]`. O nome do
arquivo é livre: quem identifica o elemento é o campo `id`.

Regras gerais:

- Identificadores têm só letras minúsculas sem acento, números e `_`, e começam por letra.
  Não se repetem no mesmo tipo de elemento. Os de objetos não se repetem na campanha toda.
- Nomes e títulos têm até 40 letras; respostas de diálogo e objetivos, até 90; textos de testes, até 200;
  narrações, até 1200; os demais textos, até 400. Só estes últimos podem ter quebra de linha.
- Campos desconhecidos são recusados, para que um erro de digitação não passe despercebido.
- Se um mesmo campo for escrito duas vezes em um objeto, vale o último, sem aviso.
- Cada arquivo tem até 1 MB e até 32 níveis de listas e objetos, um dentro do outro.

## Exemplo mínimo

`campaign.json`:

```json
{
  "format": 1,
  "id": "lost_key",
  "name": "A chave perdida",
  "description": "Uma aventura curta.",
  "version": "1.0.0",
  "start": {"map": "village", "entry": "start"},
  "chapters": [
    {"id": "one", "name": "A praça", "description": "Tudo começa aqui.", "quests": ["find_key"]}
  ]
}
```

`maps/village.json`:

```json
{
  "id": "village",
  "name": "Vila",
  "scene": "village",
  "entities": [
    {
      "kind": "sign", "id": "board", "name": "Mural", "spot": "notice_board",
      "pages": ["Perdi minha chave perto do baú."],
      "effects": [{"start_quest": "find_key"}]
    },
    {
      "kind": "chest", "id": "box", "name": "Baú", "spot": "plaza_corner",
      "pages": ["A chave está aqui!"]
    }
  ]
}
```

`quests/find_key.json`:

```json
{
  "id": "find_key",
  "name": "A chave",
  "description": "Encontre a chave perdida.",
  "objectives": [
    {
      "id": "open_box", "text": "Abra o baú da praça.",
      "goal": {"open": "box"}
    }
  ]
}
```

Um exemplo com todos os elementos está em `campaigns/missing_villager`.

## Exemplos na campanha de demonstração

`campaigns/missing_villager` usa todos os recursos abaixo. (Contém a história inteira: jogue antes de ler.)

| Para fazer | Veja |
| --- | --- |
| Objetivos em paralelo, e um que espera por todos | `quests/missing_teo.json` |
| Objetivo oculto, revelado por uma placa | `find_glade`, em `quests/charcoal_trail.json`, e `old_signpost`, em `maps/forest.json` |
| Missão secundária que pode fracassar | `marta_tea`, em `quests/side_quests.json`, e `tea_too_late`, em `narrations/story.json` |
| Conversa que muda com a história | `dialogues/helena.json` |
| Resposta só para certos personagens | `dialogues/ivo.json` |
| Decisão, com uma saída a mais para quem explorou | `dialogues/teo.json` |
| Baú que abre com uma chave ou com ferramentas de ladrão | `teo_chest`, em `maps/smithy.json`, e `pick_teo_lock`, em `checks/story.json` |
| Teste em que a falha também abre o baú, mas custa quase tudo | `force_alcove`, em `checks/story.json` |
| Convencer alguém, com uma fala para cada resultado | `convince_ivo`, em `checks/story.json`, e `dialogues/ivo.json` |
| Teste pedido pelo mestre, com dificuldade secreta, que quem tem Percepção passiva alta nem precisa fazer | `notice_glade`, em `checks/story.json`, e `glade_noticed`, em `narrations/story.json` |
| Teste em grupo e teste de resistência | `falling_stones` e `mushroom_spores`, em `checks/story.json` |
| Um teste que ajuda em outro | `read_tracks` dá vantagem em `convince_ivo`, que dá vantagem em `notice_glade` |
| Encontro com uma saída sem luta | `basket_rats`, em `encounters/story.json`, e `distract_rats`, em `checks/story.json` |
| Inimigos que mudam com o tamanho do grupo e a dificuldade, NPC que luta, reforços e objeto usado como arma | `toll_gang`, em `encounters/story.json`, e `dialogues/vado.json` |
| Acampamento, com conversas e noites que dependem do que o grupo fez | `camps/forest.json` |
| Hospedagem com a primeira noite de graça, negociação e trabalho no lugar do pagamento | `inns/oak_tavern.json` e `dialogues/rosa.json` |
| Narração que muda com a hora, e outra que espera o anoitecer | `first_howl_at_night` e `first_night`, em `narrations/story.json` |
| Uma pausa além do limite, liberada pela história | `breath_before_the_cave`, em `narrations/story.json` |
| Chave e itens da história | `items/story.json` |
| Lojas, com um item que só aparece depois, descontos e reposição | `shops/village.json`, e `village_return`, em `narrations/story.json` |
| Objeto que reage a uma magia | `apple_basket` e `toll_chest`, em `maps/forest.json` |
| Uma magia que ajuda em um teste | `toll_logs`, em `maps/forest.json`, e `scare_toll`, em `checks/story.json` |
| Aura que só quem sente magia nota, e que também é uma pista | `wolf_inscription`, em `maps/cave.json` |
| O que só se vê com uma luz | `dark_wall` e `wall_paintings`, em `maps/cave.json` |
| Curar alguém em uma conversa, com uma magia ou com um item | `dialogues/teo.json` |
| Experiência por uma descoberta | `glade_story`, em `maps/forest.json` |
| Pagar para evitar uma luta | A resposta `"Trinta moedas"`, em `dialogues/vado.json` |
| Ferramenta que ajuda em um teste | O pé de cabra, em `force_alcove`, em `checks/story.json` |
| Missão cumprida antes de ser pedida | `toll_news`, em `dialogues/ivo.json` |
| Enigma de alavancas | `maps/cave.json`, com as regras `grate_opens` e `grate_stuck`, em `narrations/story.json` |
| NPC que muda de lugar | Téo, em `maps/cave.json`, `maps/village.json` e `maps/house.json` |
| Objeto que só existe durante uma missão | `lost_crate`, em `maps/forest.json` |
| Missão aberta pelo mestre | `gate_opens`, em `narrations/story.json` |
| Um sino, um uivo, um silêncio e a música de um momento | `opening`, `first_howl`, `decision_take` e `shrine_found`, em `narrations/story.json` |
| Música própria de uma luta e de um lugar depois que a história muda | `toll_gang`, em `encounters/story.json`, e `maps/house.json` |
| Finais diferentes e um encerramento comum | `ending_keep`, `ending_take`, `ending_share` e `epilogue`, em `narrations/story.json` |
| Abertura com título, imagens e nome do capítulo | `opening`, em `narrations/story.json` |
| Um parágrafo que passa por várias imagens | `decision_share`, em `narrations/story.json` |
| Cena que espera a confirmação de todos | `decision_keep`, `decision_take` e `decision_share`, em `narrations/story.json` |
| Resumo do fim, com o que veio de cada decisão | `closing`, em `epilogue`, em `narrations/story.json` |
| Jeito de falar do mestre em uma luta e em uma noite | `encounters/story.json` e `camps/forest.json` |

## Elementos

Campos em **negrito** são obrigatórios. Listas obrigatórias precisam de ao menos um item.

### `campaign.json`

| Campo | Conteúdo |
| --- | --- |
| **`format`** | Versão deste formato. Hoje, `1` |
| **`id`**, **`name`**, **`description`** | Identificador, nome e descrição |
| **`version`** | Versão da campanha, escolhida pelo autor, como `"1.0.0"` |
| **`start`** | Onde a aventura começa: **`map`** e **`entry`** |
| **`chapters`** | Capítulos, na ordem da história: **`id`**, **`name`**, **`description`**, **`quests`** |
| `show_difficulty` | `false` para o grupo não ver a dificuldade dos testes. Cada teste pode mudar isso |
| `gold` | Ouro com que cada personagem começa. Sem ele, nenhum |
| `carry_limit` | `false` para o peso não contar |
| `clock` | Faz o tempo passar: `start`, a hora em que a aventura começa (8, sem ela), e `pace`, os minutos da história a cada minuto de exploração (40, sem ele; 0 para o tempo só passar nos descansos) |
| `short_rests` | Descansos curtos entre dois longos, de 0 a 9. Sem ele, 2 |
| `language` | Idioma dos textos e da voz, como `"pt_BR"`. Sem ele, esse mesmo |
| `region` | O [mapa da região](#mapa-da-região): **`name`** e `features`, os desenhos |

Toda missão pertence a exatamente um capítulo.

### `maps`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome exibido |
| **`scene`** ou **`layout`** | Um dos dois: `scene`, um cenário do jogo, que vários mapas podem usar; ou `layout`, o caminho de um [mapa da própria campanha](CAMPAIGN_ARCHITECTURE.md#mapas-da-campanha), como `"layouts/vila.json"` |
| `mood` | Clima ao chegar, que a trilha sonora acompanha: `calm`, `cheerful`, `mysterious`, `tense`, `sad` ou `triumphant`. Sem ele, `calm` |
| `setting` | Ambiente, que escolhe a música e os sons do lugar: `village`, `forest`, `tavern`, `house`, `cave`, `road` ou `castle`. Sem ele, `road` |
| `sounds` | [Música e ambiente próprios](#som) |
| `entities` | O que há no mapa |

Com `clock`, a vila e a floresta clareiam e escurecem com a hora. Os lugares fechados têm luz própria.

Cenários disponíveis:

| `scene` | Entradas | Pontos (`spot`) |
| --- | --- | --- |
| `village` | `start`, `tavern`, `shop`, `smithy`, `house`, `forest` | `plaza_center`, `notice_board`, `plaza_corner`, `forest_gate`, `forest_guard`, `gate_tracks`, `tavern_door`, `shop_door`, `smithy_door`, `house_door`, `forest_path` |
| `tavern` | `door` | `exit`, `innkeeper`, `hearth`, `table`, `corner`, `counter`, `center` |
| `house` | `door` | `exit`, `resident`, `bedside`, `table`, `dresser`, `corner` |
| `smithy` | `door` | `exit`, `smith`, `chest`, `workbench`, `anvil`, `corner` |
| `shop` | `door` | `exit`, `shopkeeper`, `display`, `shelf`, `crates` |
| `forest` | `village`, `cave` | `village_exit`, `cave_mouth`, `signpost`, `riverbank`, `bridge_end`, `crossroads`, `camp_fire`, `camp_left`, `camp_right`, `camp_log`, `mushrooms`, `old_oak`, `cave_side`, `trail`, `hidden_glade`, `apple_basket`, `rat_nest`, `camp_edge`, `wolf_watch`, `toll_lookout`, `toll_chief`, `toll_stash`, `toll_logs` |
| `cave` | `mouth` | `exit`, `gate`, `lever_left`, `lever_middle`, `lever_right`, `book`, `bones`, `alcove`, `hall`, `entrance`, `altar`, `captive`, `shrine_left`, `shrine_right` |

Toda entidade tem **`kind`** e **`spot`**, e pode ter `if`: as condições para estar no mapa. Se elas
mudarem com o grupo ali, a entidade surge ou some aos poucos, assim que nenhuma janela estiver aberta.
Como ninguém age sozinho nesse momento, elas não podem citar raça, classe, atributo, proficiência nem
`can_cast`.

- `npc` só tem mais o campo **`npc`**. Um NPC pode estar em vários lugares, com condições diferentes.
- `region` é uma área invisível em volta do ponto, com **`id`** e `radius`, o raio em pixels (96, sem ele;
  um personagem tem cerca de 20 de largura). Publica `region_entered` quando o primeiro do grupo chega.
- Os outros tipos são objetos.

#### Objetos

Campos comuns a todos:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome exibido |
| `look` | Aparência, entre as do tipo. Sem ele, a comum |
| `state` | Estado inicial, se não for o primeiro do tipo |
| `action` | O que o aviso diz, como `"Abrir o baú de Téo"`. Sem ele, o verbo do tipo e o nome |
| `locked` | Tranca: **`text`**, o que se lê ao tentar usar, `if` e `check`. Vale enquanto as condições forem verdade; sem `if`, sempre. Com `check`, quem tenta pode passar no [teste](#checks) para abrir |
| `check` | [Teste](#checks) pedido depois do uso, enquanto alguém puder tentar. Não vale em passagens |
| `effects` | Efeitos do primeiro uso |
| `spells` | Como o objeto [reage a magias](#magias-em-objetos) |
| `aura` | A [magia que há nele](#magias-em-objetos) |

Campos, estados e aparências de cada tipo:

| `kind` | Campos próprios | Estados | `look` |
| --- | --- | --- | --- |
| `door` | `to` (`map` e `entry`), `pages` (lido ao abrir). Sem `to`, `locked` é obrigatório | `closed`, `open` | `grate`, `fence`, `house` (sem desenho, para portas que já estão no cenário) |
| `chest` | **`pages`**, `empty_text` (lido depois da primeira vez), `loot` | `closed`, `open` | |
| `sign` | **`pages`** | `unread`, `read` | `board` |
| `book` | **`pages`** | `unread`, `read` | `table` |
| `lever` | `pages`, `toggles`, `effects_off` | `off`, `on` | |
| `clue` | **`pages`** | `hidden`, `found` | `papers`, `bones`, `charcoal`, `tools`, `basket`, `lumber`. Sem `look`, só o brilho |
| `campfire` | `pages` (lido ao acender), `rest_text` (lido ao usar o fogo aceso), [`rest`](#descansos), `meal` | `unlit`, `lit` | |
| `exit` | **`to`** (`map` e `entry`), `pages` (lido na primeira vez) | `unused`, `used` | Sem desenho |

- O estado de um objeto vale até o fim da aventura, mesmo que o grupo saia do mapa e volte.
- Uma `door` com `to` e uma `exit` levam a outro mapa. A porta se usa com o botão; a saída, pisando
  nela. O grupo só viaja quando todos os que têm controle chegam perto. `locked` pode voltar a
  fechar a passagem.
- As condições de `locked` podem citar o personagem de quem tenta: um baú pode abrir só para um
  ladino ou para quem tem força 14.
- `loot` é a [recompensa](#recompensas) do baú.
- Uma alavanca com `effects_off` pode voltar atrás: cada movimento aplica `effects` ou
  `effects_off`. Com `"toggles": true`, também volta atrás, sem precisar de efeitos: serve para enigmas em
  que o que importa é a posição de várias. Sem nenhum dos dois, só se move uma vez. O mecanismo é outro objeto, mudado por `set_object`.

#### Magias em objetos

Quatro magias se conjuram em um objeto ao alcance, sem parede no caminho: `fire_bolt`, `mage_hand`, `knock` e
`dispel_magic`. Algumas coisas funcionam sem a campanha escrever nada:

| Magia | Em qualquer objeto |
| --- | --- |
| `mage_hand` | Usa de longe portas, baús e alavancas que não estejam trancados nem levem a outro mapa |
| `knock` | Abre uma tranca que tenha `check`, como se o teste tivesse dado certo. As outras são da história e resistem |
| `fire_bolt` | Acende uma fogueira |

`spells` escreve o resto: até 4 reações, e vale a primeira da magia cujo `if` for verdade. Cada uma acontece uma
vez.

| Campo | Conteúdo |
| --- | --- |
| **`spell`** | A magia |
| `if` | Condições |
| `pages`, `effects` | O que se lê e o que acontece |
| `use` | `true` se quem conjura também usa o objeto, mesmo trancado |

`aura` é a magia do próprio objeto. Só aparece a quem conjurou Detectar Magia:

| Campo | Conteúdo |
| --- | --- |
| **`school`** | `abjuration`, `conjuration`, `divination`, `enchantment`, `evocation`, `illusion`, `necromancy` ou `transmutation`. Define a cor do brilho |
| **`text`** | O que se sente |
| `effects` | Efeitos da primeira vez |

```json
{
  "spell": "mage_hand",
  "pages": ["Uma mão de luz leva a maçã embora, e os ratos vão atrás."],
  "effects": [{"avoid_encounter": "basket_rats"}]
}
```

**Magia é um caminho a mais, nunca o único.** Um grupo pode não ter quem conjure: uma campanha cuja missão
principal dependa de uma magia é recusada.

### Mapa da região

O grupo abre o mapa da região com **M** ou com o botão **Create** (Share no DualShock 4, Back no
Xbox). Ele mostra, em pergaminho, onde o grupo está, os lugares conhecidos, as estradas entre eles e as
marcas das missões. O resto fica coberto de névoa. Quem abriu escolhe um lugar com as direções e,
confirmando duas vezes, o grupo viaja: as horas passam e pode acontecer algo no caminho.

O mapa tem 96 por 54 quadrinhos, contados a partir do canto de cima, à esquerda.

`region`, em `campaign.json`:

| Campo | Conteúdo |
| --- | --- |
| **`name`** | Nome da região, na fita do mapa |
| `features` | Desenhos: **`kind`**, **`points`** e `name`. `forest`, `lake`, `marsh` e `fields` são áreas, com os pontos em volta; `river` é uma linha; `mountains` e `hills` põem um símbolo em cada ponto |

`places`, um lugar por item:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome |
| **`kind`** | Desenho: `village`, `town`, `farm`, `forest`, `cave`, `mine`, `ruin`, `tower`, `camp`, `castle`, `shrine` ou `landmark` |
| **`at`** | Onde fica, como `[20, 30]` |
| `description` | O que o grupo sabe do lugar |
| `map` e `entry` | Mapa e entrada por onde o grupo chega. Sem eles, é só um marco no desenho |
| `inside` | Outros mapas que ficam no lugar, como o interior de uma casa ou os andares de uma mina. Daí o grupo não viaja: primeiro sai para `map` |
| `known_if` | Quando o lugar aparece. Sem ele, só depois de o grupo estar lá; com `[]`, desde o começo; com condições, quando forem verdade, como depois de alguém contar dele |

Um mapa fica em um só lugar.

`roads`, uma estrada por item, que vale nos dois sentidos:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`from`**, **`to`** | Identificador e os dois lugares, ambos com `map` |
| **`hours`** | Horas de viagem, de 1 a 72 |
| `name` | Nome, como "Estrada do Rio" |
| `points` | Curvas, de `from` para `to` |
| `known_if` | Condições para a estrada aparecer, além de os dois lugares serem conhecidos. Serve a atalhos e trilhas secretas |
| `events` | O que pode acontecer no caminho: **`id`**, **`effects`**, `if` e `chance`, de 1 a 100 (100, sem ela) |

A viagem segue o caminho mais curto pelas estradas conhecidas. Em cada estrada, vale o primeiro
acontecimento que ainda não aconteceu, com `if` verdadeiro, e que passar no dado; numa viagem, só um.
Cada acontecimento acontece uma vez só, e o dado de cada tentativa fica gravado: carregar o jogo não muda a
sorte. Os efeitos são os de sempre, como narrar, anotar, dar uma recompensa ou começar um teste. Um efeito
`travel` interrompe a viagem e leva o grupo a outro mapa, como uma emboscada na estrada; uma luta precisa
de um mapa, então combine os dois.

Um objetivo de missão com `place` marca esse lugar no mapa enquanto estiver aberto. A análise de alcance
conhece as viagens: um lugar só alcançável pela estrada não é um beco.

```json
{
  "id": "mill_road", "from": "village", "to": "mill", "hours": 2, "name": "Estrada do Moinho",
  "points": [[30, 28]],
  "events": [{
    "id": "broken_cart", "chance": 50,
    "effects": [{"narrate": "Uma carroça tombada bloqueia metade da estrada."}, {"check": "cart"}]
  }]
}
```

`demos/region_preview` fotografa o mapa da região de uma campanha, como no começo ou, com `tudo`, com
todos os lugares visitados.

### `npcs`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome exibido |
| **`race`** | `human`, `elf`, `dwarf`, `halfling` |
| **`class`** | `warrior`, `mage`, `rogue`, `cleric` |
| **`dialogue`** | Conversa que ele inicia |
| `appearance` | `skin`, `hair_style`, `hair_color`, `beard`, `outfit_color`: posição da escolha, a partir de 0, na ordem da tela de aparência |

### `dialogues`

| Campo | Conteúdo |
| --- | --- |
| **`id`** | Identificador |
| **`starts`** | Começos possíveis: **`node`** e `if`. Vale o primeiro cujas condições forem verdade |
| **`nodes`** | Falas: **`id`**, **`text`**, `effects` e `options` ou `next` |

Cada fala tem até 5 itens em `options`. Cada um tem **`text`**, `if`, `effects` e `next` ou `check`.
Sem nenhum dos dois, a conversa termina. Para ninguém ficar preso, o último começo não pode ter `if`, e
ao menos uma opção de cada fala não pode ter `if` nem `check`.

`check` pede um [teste](#checks), e a conversa continua conforme o resultado. Ele tem **`id`**, o teste, e
`success` e `failure`, as falas seguintes. A opção só aparece para quem pode tentar. É bom o texto dizer o
que será testado, como em `"Segredo nenhum vale a vida dele. (Persuasão)"`.

### `quests`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`**, **`description`** | Identificador, nome e descrição |
| **`objectives`** | Objetivos, na ordem de exibição. No máximo 10 |
| `kind` | `main`, da história principal, ou `side`, secundária. Sem ele, `main` |
| `requires` | Condições para ela poder começar, como outra missão concluída |
| `reward` | [Recompensa](#recompensas) de concluí-la |
| `on_complete` | Efeitos ao concluir todos os objetivos obrigatórios |
| `on_fail` | Efeitos ao fracassar |

| Estado | Quando |
| --- | --- |
| `locked` | `requires` ainda não é verdade. `start_quest` não tem efeito |
| `available` | Pode começar |
| `active` | Começou |
| `completed`, `failed` | Terminou. Não recomeça |

`inactive`, em uma condição, vale tanto para `locked` quanto para `available`.

Cada objetivo tem:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`text`** | Identificador e texto exibido |
| `after` | Objetivos anteriores que precisam ser concluídos antes. Sem ele, o objetivo aparece junto com os outros, e o grupo escolhe a ordem |
| `optional` | `true` se a missão puder terminar sem ele |
| `hidden` | `true` para só aparecer, e só poder ser concluído, depois do efeito `reveal_objective` |
| `goal` | Meta que o conclui |
| `done_when` | Evento que o conclui, se ocorrer com o objetivo já disponível |
| `effects` | Efeitos ao concluí-lo |

Use `goal` para os casos comuns e `done_when` para os demais. Sem nenhum dos dois, o objetivo espera o
efeito `complete_objective`.

| Meta | Concluída quando o grupo |
| --- | --- |
| `{"talk": "ana"}`, `{"return": "ana"}` | Termina uma conversa com o NPC, começada depois de o objetivo aparecer |
| `{"find": "old_map"}` | Recebe o item, em qualquer recompensa |
| `{"investigate": "tracks"}` | Examina a pista, a placa ou o livro |
| `{"open": "box"}` | Abre o baú ou a porta |
| `{"activate": "lever"}` | Aciona a alavanca ou acende a fogueira |
| `{"visit": "forest"}` | Está no mapa |
| `{"reach": "clearing"}` | Chega à região |
| `{"decide": "fate"}` | Toma a decisão |
| `{"overcome": "wolves"}` | Vence ou evita o encontro |

Fora as conversas, vale o que já foi feito: se o baú já estava aberto quando o objetivo aparece, ele é
concluído na hora.

Toda missão precisa de um efeito `start_quest` em algum lugar.

### Recompensas

`loot`, `reward` e o efeito `reward` têm os mesmos campos: `text`, a parte narrativa, como
`"A gratidão da vila"`; `gold`; `experience`; e `items`, uma lista de **`id`** e `count`, com itens do jogo
(`data/items`) ou [da campanha](#items). O ouro, as chaves e os itens de missão são do grupo. O resto quem
joga divide em uma janela, e fica na bolsa do grupo se ninguém o levar.

A `experience` é de cada herói, inteira. Já a dos inimigos de um encontro é dividida pelo grupo, e vale o mesmo
para quem o evita. Os níveis 2 a 5 pedem 300, 900, 2.700 e 6.500 no total.

| Na campanha de demonstração | Experiência |
| --- | --- |
| Uma descoberta, como pinturas ou rastros | 25 |
| Missão secundária | 75 a 100 |
| Cada capítulo | 300 a 600 |

O primeiro capítulo, sem lutas, leva todos ao nível 2 antes da floresta, e o segundo, ao nível 3 antes da
caverna.

### `items`

Itens próprios da história. Têm o mesmo formato dos de `data/items`, descrito em `src/items/item_schema.gd`,
e não podem repetir o `id` de um deles.

```json
{
  "id": "mill_key",
  "name": "Chave do moinho",
  "description": "Pesada, com um dente quebrado.",
  "category": "key",
  "icon": "iron_key"
}
```

- `category` é `weapon`, `armor`, `shield`, `potion`, `consumable`, `food`, `tool`, `material`, `treasure`,
  `key`, `quest` ou `artifact`. Os `key` e `quest` são do grupo: ninguém os vende nem os joga fora.
- `icon` é um desenho de `assets/icons/items`. `weight` vai em gramas, e `value`, em peças de cobre: 100
  valem uma de ouro.
- `stack` é quantos cabem em um espaço da mochila.
- O nome tem até 28 letras, e a descrição, até 200.

### `shops`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome da loja |
| **`npc`** | Quem atende |
| **`stock`** | O que vende: **`item`**, `count` (sem ele, nunca acaba), `price` em cobre (sem ele, o do item) e `if` |
| `buys` | Categorias que também compra. Sem ele, só vende |
| `prices` | Até 3 descontos ou aumentos: **`text`**, o motivo exibido, **`percent`**, de -50 a 100, e **`if`** |

A loja abre com o efeito `open_shop`, em uma conversa. Quem conversou compra para si, com o ouro do grupo, e
pode vender o que é seu ou da bolsa do grupo. Ela paga metade do valor, e o valor inteiro por tesouros e
materiais. O que foi vendido passa a fazer parte do estoque. `restock` devolve ao estoque o que acabou.

### `encounters`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`**, **`description`** | Identificador, nome e descrição, que o mestre conta ao começar |
| `voice` | [Como ele a conta](#voz) |
| **`map`**, **`spot`** | Onde ocorre |
| **`enemies`** | Inimigos, como descrito abaixo. No máximo 8 em cada tamanho de grupo |
| `when`, `if` | Evento que o provoca e condições para isso. Sem `when`, use o efeito `start_encounter` |
| `visible` | `false` para os inimigos só aparecerem quando a luta começar. Sem ele, esperam à vista |
| `ambush` | `true` se os inimigos atacam escondidos: quem não os notar perde o primeiro turno. Pede `"visible": false` |
| `surprised_if` | Condições para os inimigos serem pegos de surpresa |
| `goal` | `{"defeat": "grupo"}` para bastar vencer um grupo, ou `{"survive": 5}` para aguentar essas rodadas. Sem ele, é preciso vencer todos |
| `retreat` | `false` se o grupo não puder fugir pela borda |
| `flee_at` | De 0 a 99: os inimigos fogem quando restar esta porcentagem da força deles, somando a vida de cada um. Com 0, lutam até o fim |
| `objects` | Até 4 objetos do mapa que servem de arma |
| `reward` | [Recompensa](#recompensas), somada à experiência de cada inimigo |
| `music` | [Música](#som) da luta. Sem ela, a comum, `battle` |
| `victory_text`, `retreat_text`, `defeat_text` | O que se lê no resumo |
| `on_victory`, `on_retreat`, `on_avoid` | Efeitos de vencer, de fugir e de evitar |

Cada item de `enemies`:

| Campo | Conteúdo |
| --- | --- |
| **`creature`** | Criatura do catálogo: `bandit`, `giant_rat`, `goblin`, `orc`, `skeleton` ou `wolf` |
| **`count`** | Quantos, para grupos de 1, 2, 3 e 4 heróis: `[1, 1, 2, 3]` |
| `story`, `challenge` | As mesmas quantidades nas dificuldades História e Desafio. Sem elas, vale `count` |
| `name` | Nome próprio |
| `spot` | Ponto de partida, se não for o do encontro |
| `npc` | NPC do mesmo mapa que entra na luta. O combatente toma o lugar dele, e ele volta depois, se as condições dele ainda valerem |
| `behavior` | `aggressive`, `defensive`, `stealthy` ou `ranged`, no lugar do jeito da criatura |
| `group` | Nome do grupo, para `goal` |
| `round` | Rodada em que chega, de 1 a 20 |

Cada item de `objects` tem **`object`**, o objeto do mapa; **`action`**, o que o jogador lê, como
`"Derrubar as toras"`; **`damage`**, como `"2d6"`; **`type`**, o tipo do dano; **`save`** e
**`difficulty`**, o atributo e a dificuldade da resistência, que corta o dano pela metade; e `radius`, em
pés, `uses` e `condition`, como `prone`, opcionais.

```json
{
  "id": "camp_wolves",
  "name": "Os lobos do acampamento",
  "description": "Lobos guardam o acampamento.",
  "map": "forest",
  "spot": "camp_left",
  "when": {"event": "region_entered", "region": "camp"},
  "enemies": [{"creature": "wolf", "count": [1, 2, 3, 4], "challenge": [1, 3, 4, 5]}],
  "flee_at": 34,
  "on_victory": [{"journal": "O grupo venceu os lobos."}]
}
```

Um encontro acaba de três jeitos: `won`, vencido; `avoided`, evitado; `fled`, com a fuga do grupo. Os dois
primeiros, juntos, são `over`, e valem a mesma recompensa, uma só vez. Depois de uma fuga, ele pode
acontecer de novo. Na derrota, a história volta para antes da luta, então não há efeito de derrota.

**Ofereça uma saída sem luta.** O efeito `avoid_encounter`, no sucesso de um teste, em uma resposta ou no
uso de um objeto, resolve o encontro em paz. Todo encontro da campanha de demonstração tem uma.

#### Como calibrar

Um grupo começa no nível 1, e os dados são de verdade. Conte com o nível em que ele chega ao encontro: magias e
talentos pesam muito. Como referência, na campanha de demonstração um lobo por herói é um bom desafio no nível
2, e três esqueletos, para um par no nível 3. Quem joga sozinho precisa de menos que a metade de um par: ninguém
divide os golpes nem o socorre. Use `story` para quem só quer a história e `challenge` para quem quer sofrer. O
jogo nunca muda dados nem atributos.

### Descansos

Nada se recupera sozinho entre as lutas: quem diz onde e quando dá para descansar é a campanha. As regras e os
limites estão em [REST_DESIGN.md](REST_DESIGN.md). Há três formas:

| Forma | Quantas vezes |
| --- | --- |
| Um acampamento, em `camps` | Sempre que o grupo quiser, com os limites do dia e uma refeição por pessoa a cada noite |
| Uma hospedagem, em `inns` | Sempre que o grupo puder pagar, com os limites do dia |
| Um descanso da história: `"rest": "short"` em uma `campfire`, ou o efeito `{"rest": "long", "id": "inn_night"}` | Uma só vez |

Nos da história, `"meal": true` inclui a comida. Sem ele, cada um come uma refeição do que leva no descanso longo, e
quem não tiver não melhora da exaustão. Se ninguém precisar, o descanso fica para depois.

Os espaços de magia só voltam com descansos longos, e quem mais os gasta é quem tem menos vida. Deixe ao menos um
lugar para dormir antes de cada trecho com lutas.

### `camps`

Um acampamento fica em volta de uma `campfire` do mapa. Usar o fogo já aceso leva o grupo até ele.

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome. O `id` não pode ser o de outro descanso |
| **`object`** | A `campfire`. Ela não pode ter `rest`, e cada uma só tem um acampamento |
| `if`, `closed_text` | Condições para acampar e o que o grupo lê quando elas não valem. Com inimigos por perto, nunca dá |
| `text` | O que se lê ao chegar |
| `rests` | Descansos que o lugar permite. Sem ele, `["short", "long"]` |
| `meal` | `true` se houver comida para todos |
| `scene` | Cenário. Só há `clearing`, uma clareira na mata |
| `sounds` | [Música e ambiente próprios](#som) |
| `talks` | Até 8 conversas do grupo: **`id`**, **`name`**, **`pages`**, `if` e `effects`, que só acontecem na primeira vez. `{hero}` vira o nome de quem cumpre as condições |
| `nights` | Até 12 acontecimentos da noite |

Cada um dos `nights` só acontece uma vez, e no máximo um por noite, na ordem em que foram escritos:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`text`** | Identificador e texto, que aparece no meio do descanso longo |
| `title`, `if`, `effects` | Título, condições e efeitos |
| `voice` | [Como o mestre a conta](#voz) |
| `interrupts` | `true` para acordar o grupo: o descanso não vale, mas também não gasta nada. É o que se usa com `start_encounter` |
| `asked` | `true` para só acontecer se o mestre pedir. O mestre do jogo pede depois que as outras noites acabam |

```json
{
  "id": "old_mill",
  "name": "Moinho velho",
  "object": "mill_fire",
  "if": [{"encounter": "mill_bats", "is": "over"}],
  "closed_text": "Há asas demais no telhado para alguém dormir.",
  "nights": [
    {"id": "owl", "text": "Uma coruja passa a noite inteira perguntando quem está aí.", "if": [{"day": 2}]}
  ]
}
```

### `inns`

Uma hospedagem abre com o efeito `open_inn`, em uma conversa. Tem os campos de um acampamento, menos `object` e
`scene`, e mais estes:

| Campo | Conteúdo |
| --- | --- |
| **`price`** | Preço da noite por pessoa, em peças de cobre. 100 são uma peça de ouro |
| `prices` | Descontos e aumentos, como nas [lojas](#shops): **`text`**, **`percent`** e **`if`**. Somados, vão até 100% |
| `free_if`, `free_text` | Condições para a noite ser de graça e o motivo, que aparece na janela |
| `meal` | `false` para não incluir o jantar |

O grupo só paga quando todos aceitam, e só se puder dormir. Para uma negociação, ligue um desconto ao resultado
de um teste. Para quem não tem ouro, deixe outra saída, como um trabalho que crie a marca usada em `free_if`.

### `narrations`

| Campo | Conteúdo |
| --- | --- |
| **`id`** | Identificador |
| **`when`**, `if` | Evento que a provoca e condições para isso |
| `text`, `title` | O que o mestre narra e o título. Um texto longo é dividido em páginas |
| `wait` | `true` para parar o grupo até alguém confirmar. Sem ele, o texto aparece em uma faixa e some sozinho; se o grupo mudar de mapa antes disso, o resto do texto se perde |
| `after` | Narrações que precisam vir antes. Se o evento ocorrer cedo demais, esta espera por elas |
| `record` | `true` para copiar o texto no diário |
| `effects` | Efeitos, aplicados quando ela é contada |
| `repeat` | `true` para narrar todas as vezes, e não só na primeira. Não combina com `effects`, `record` nem `shots` |
| `voice` | [Como o mestre a conta](#voz) |
| `shots` | Conta em uma [cena](#cenas), no lugar de `text` |
| `music` | Música enquanto ela estiver na tela. Depois, volta a do lugar. Pede `wait` ou `shots` |
| `then` | O que libera o grupo no fim: `continue`, o tempo; `anyone`, alguém confirmar; `everyone`, todos confirmarem. Sem ele, uma cena segue sozinha, e uma janela espera alguém |
| `skip` | `false` se a cena não puder ser pulada nem apressada. Use com cuidado: quem joga de novo a verá inteira |
| `closing` | [Encerra a campanha](#encerramento) |

São as regras do mestre. Sem `text`, a narração é só uma regra: quando algo acontecer, aplique os
`effects`. É assim que a campanha libera objetivos, muda objetos ou cobra o preço de uma decisão:

```json
{
  "id": "flame_returns",
  "when": {"event": "object_state_changed", "object": "altar", "state": "lit"},
  "if": [{"decision": "stone", "is": "keep"}],
  "text": "A chama sobe, azul.",
  "wait": true,
  "record": true,
  "effects": [{"set_object": "grate", "to": "open"}, {"mood": "triumphant"}]
}
```

Guarde as janelas e as cenas para o que importa: aberturas, descobertas, decisões e finais. Para o resto, a faixa conta
sem parar ninguém.

| Momento | `when` |
| --- | --- |
| Abertura | `adventure_started` |
| Capítulo | `quest_completed`, da última missão do anterior |
| Lugar ou região | `map_entered` ou `region_entered` |
| Objeto misterioso ou enigma | `object_used` ou `object_state_changed` |
| Teste importante | `check_resolved`, com `passed` |
| Antes e depois de uma luta | A `description` do encontro, e `encounter_resolved` |
| Acampamento e noite | `camp_started`, `heroes_rested`, `period_changed`, e os `nights` |
| Decisão e consequência | `decision_made`, com `choice` |
| Final | `quest_completed` ou `flag_changed` |

#### Cenas

Uma cena mostra até 12 tomadas em tela cheia, com ilustrações, títulos, legendas e música. Cada item de `shots` precisa de
uma imagem, um texto ou um título:

| Campo | Conteúdo |
| --- | --- |
| `image` | Ilustração, em PNG, JPG ou WebP, com o caminho a partir da pasta da campanha. O ideal são 1920 por 1080 pixels. Sem ela, continua a da tomada anterior |
| `text` | O que o mestre conta, com até 400 letras. Todas as tomadas somam até 1200 |
| `continues` | `true` se o texto continua o parágrafo da tomada anterior. É o que aparece no diário |
| `voice` | [Como ele conta](#voz) |
| `title`, `subtitle` | Letreiro no meio da tela |
| `chapter` | O `id` de um capítulo, para o letreiro ser o nome dele |
| `from`, `to` | Enquadramentos: a câmera vai de um ao outro. `x` e `y`, de 0 a 100, são o centro, e `zoom`, de 100 a 300, a aproximação. Sem `to`, fica parada |
| `time` | Duração mínima, em milissegundos. A voz ou a leitura podem pedir mais |
| `fade` | Como ela entra: `cross`, por cima da anterior; `black`, pelo preto; `cut`, de uma vez. Sem ele, `cross` |
| `music`, `sound` | Música a partir dela e [som](#som) ao entrar |

```json
{
  "id": "mill_found",
  "when": {"event": "region_entered", "region": "mill_yard"},
  "title": "O moinho",
  "music": "mystery",
  "shots": [
    {"image": "images/mill.png", "chapter": "mill", "time": 4000, "fade": "black"},
    {
      "image": "images/mill_door.png",
      "text": "A roda gira, mas o rio secou há anos.",
      "voice": {"style": "suspense"},
      "from": {"x": 30, "y": 60, "zoom": 110},
      "to": {"x": 60, "y": 45, "zoom": 140}
    }
  ],
  "record": true
}
```

Use só imagens que você possa distribuir. As da campanha de demonstração são montadas com a arte do próprio jogo, por
`demos/illustrations`.

#### Voz

`voice` diz como o mestre fala um texto. Tudo é opcional:

| Campo | Conteúdo |
| --- | --- |
| `style` | `calm`, sem ele; `mystery`, `suspense`, `danger`, `discovery`, `victory`, `tragedy` ou `ending` |
| `duck` | Quanto a música abaixa: `none`, `soft`, `normal`, sem ele; `deep` ou `silence` |
| `priority` | `low`, `normal` ou `high`. Uma fala mais importante interrompe a outra, que volta depois |
| `off` | `true` para um texto que nunca é falado, como um aviso que se repete |
| `file` | Gravação própria, em OGG, MP3 ou WAV, no lugar da voz gerada |
| `subtitles` | Só com `file`: quando cada parte do texto é dita, como `[{"at": 0, "text": "A roda gira,"}]`, com `at` em milissegundos. Sem ela, o tempo é estimado pelas letras |
| `language` | Idioma desta fala, se não for o da campanha |

A voz é feita antes, com [tools/voice](../tools/voice/README.md), que acha sozinho o que falta. A campanha não cita os
arquivos: cada um é achado pelo texto. Se o texto mudar, a voz antiga deixa de valer. Sem voz, ou com um arquivo que não
abre, o texto aparece do mesmo jeito. `voice/<idioma>/pronunciation.json` corrige uma palavra que a voz lê errado, sem
mudar a legenda.

#### Encerramento

A narração com `closing` termina a campanha. Depois dela vem um resumo: o grupo, o tempo de jogo, os dias, as missões, as
consequências e os créditos. O mundo continua aberto em seguida.

| Campo | Conteúdo |
| --- | --- |
| `title` | Título do resumo. Sem ele, `"Fim"` |
| `consequences` | Até 12 textos, **`text`**, com condições, `if`. Só aparecem os que forem verdade. Não podem citar um personagem |
| `credits` | Até 16 linhas sobre quem fez a história |

```json
"closing": {
  "consequences": [
    {"if": [{"decision": "fate", "is": "mercy"}], "text": "O moleiro voltou a moer, e ninguém pergunta o quê."}
  ],
  "credits": ["História de Fulana de Tal."]
}
```

Para finais diferentes, escreva uma cena para cada um, com um `set_flag` igual em todas, e um encerramento comum que
espere por essa marca em `when`. Escreva em `consequences` só o que o grupo já viu: o resumo não é lugar de revelar o que
ficou por descobrir.

### `checks`

Testes resolvidos nos dados, pelas regras de [RPG_RULES.md](RPG_RULES.md).

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e título da janela |
| **`text`** | A situação, lida antes de rolar |
| **`difficulty`** | De 1 a 30. Fácil é 10; média, 15; difícil, 20 |
| **`success_text`**, **`failure_text`** | O que se lê depois |
| `kind` | `ability`, de habilidade, ou `save`, de resistência. Sem ele, `ability` |
| `attribute` | Atributo usado. Sem ele, o comum da perícia. Obrigatório em resistências e com `tool` |
| `skill` | Perícia que ajuda: `acrobatics`, `animal_handling`, `arcana`, `athletics`, `deception`, `history`, `insight`, `intimidation`, `investigation`, `medicine`, `nature`, `perception`, `performance`, `persuasion`, `religion`, `sleight_of_hand`, `stealth` ou `survival` |
| `tool` | Ferramenta que ajuda, no lugar da perícia: `thieves_tools`. Só conta para quem a leva |
| `against` | Em uma resistência, a ameaça: `poison`, `charm` ou `fear`. Algumas raças têm vantagem contra elas |
| `when`, `if` | Evento que leva o mestre a pedi-lo, e condições para ele fazer sentido |
| `who` | Quem rola: `anyone`, quem o grupo escolher; `actor`, só quem usou o objeto ou respondeu; `group`, todos, e passa se ao menos metade passar. Sem ele, `anyone` |
| `only` | Condições sobre o personagem, como `[{"proficient": "thieves_tools"}]`. Quem não as cumpre não tenta nem ajuda |
| `advantage`, `disadvantage` | Até 3 motivos cada: **`text`**, com até 30 letras, e `if`, que pode citar o personagem |
| `help` | `false` se ninguém puder ajudar. Em resistências e testes em grupo, ninguém ajuda |
| `retry` | Depois de uma falha: `never`, ninguém tenta de novo; `each`, uma vez para cada personagem; `always`, sem limite. Sem ele, `never` |
| `show_difficulty` | Muda, só neste teste, a escolha da campanha |
| `on_success`, `on_failure` | Efeitos de cada resultado, aplicados quando a janela fecha |
| `decisive` | `true` se a falha puder encerrar a história principal |

```json
{
  "id": "gate_tracks",
  "name": "Rastros no portão",
  "text": "A chuva quase apagou as marcas na lama.",
  "skill": "investigation",
  "difficulty": 13,
  "advantage": [{"text": "Faro de caçador", "if": [{"proficient": "survival"}]}],
  "success_text": "Botas pequenas e, ao lado, patas enormes.",
  "failure_text": "A lama só conta que choveu.",
  "on_success": [{"set_flag": "saw_paws"}],
  "on_failure": [{"journal": "Os rastros do portão não disseram nada."}]
}
```

Um teste é pedido por um objeto (`check` ou `locked`), por uma resposta de conversa, por um efeito
`check` ou pelo mestre, com `when`. Nos dois últimos, ninguém age em especial, e `who` não pode ser
`actor`. Quem passa em uma tranca já usa o objeto, sem apertar de novo. Depois de um sucesso, o teste não é
mais pedido.

**A falha muda a história, não a encerra.** Ao abrir a campanha, o jogo percorre a história supondo que
todos os testes falhem. Se uma missão principal só puder ser concluída com sorte, ou fracassar por causa de
uma falha, a campanha é recusada. Para corrigir, ofereça outro caminho, faça a falha custar algo e seguir
adiante, ou use `"retry": "always"` com dificuldade até 19 e sem `only`. Se a derrota for mesmo um final
escrito, marque o teste com `decisive`.

## Condições

`if` é uma lista; todas precisam ser verdade.

| Condição | Verdade quando |
| --- | --- |
| `{"flag": "has_key"}` | A marca existe. Com `"is": false`, quando não existe |
| `{"quest": "find_key", "is": "active"}` | A missão está nesse estado |
| `{"objective": "open_box", "of": "find_key"}` | O objetivo foi concluído. Com `"is": false`, quando não foi |
| `{"object": "box", "is": "open"}` | O objeto está nesse estado |
| `{"decision": "fate", "is": "mercy"}` | O grupo tomou a decisão com essa escolha |
| `{"race": "elf"}`, `{"class": "mage"}` | O personagem de quem age tem essa raça ou classe |
| `{"attribute": "charisma", "min": 14}` | O atributo dele é ao menos esse. São `strength`, `dexterity`, `constitution`, `intelligence`, `wisdom` e `charisma` |
| `{"proficient": "stealth"}` | Ele é proficiente nessa perícia ou ferramenta |
| `{"passive": "perception", "min": 14}` | O valor passivo da perícia é ao menos esse: o dele ou, se ninguém age, o melhor do grupo |
| `{"check": "gate_tracks", "is": "passed"}` | O último resultado do teste foi `passed` ou `failed`, ou ele ainda está `untried` |
| `{"encounter": "wolves", "is": "over"}` | O encontro está `pending`, `won`, `avoided`, `fled` ou `over`, que é vencido ou evitado. `surrendered`: vencido com algum inimigo rendido |
| `{"rested": "inn_night"}` | O grupo já usou esse [descanso](#descansos) ou já descansou nesse acampamento ou hospedagem. Com `"is": false`, quando não |
| `{"time": "night"}` | É essa parte do dia: `morning` (6h às 12h), `afternoon` (até 17h), `dusk` (até 20h) ou `night`. Aceita `"is": false` |
| `{"day": 3}` | Já é o terceiro dia da aventura, ou depois |
| `{"item": "mill_key"}` | Quem age leva o item, ou ele está na bolsa do grupo. Sem ninguém agindo, basta alguém ter. Aceita `count` e `"is": false` |
| `{"gold": 30}` | O grupo tem ao menos esse ouro |
| `{"light": true}` | Alguém do grupo leva uma luz forte: uma tocha acesa ou a magia Luz. Com `false`, ninguém leva |
| `{"can_cast": "cure_wounds"}` | Quem age tem a magia pronta e, se não for um truque, um espaço para ela |
| `{"any": [ … ]}` | Ao menos uma condição da lista é verdade |
| `{"not": { … }}` | A condição não é verdade |

## Efeitos

| Efeito | O que faz |
| --- | --- |
| `{"set_flag": "has_key"}`, `{"clear_flag": "has_key"}` | Cria ou apaga uma marca |
| `{"start_quest": "find_key"}`, `{"fail_quest": "find_key"}` | Inicia uma missão ou dá uma missão ativa como fracassada. Cada missão só começa uma vez |
| `{"complete_objective": "open_box", "of": "find_key"}` | Conclui um objetivo |
| `{"reveal_objective": "open_box", "of": "find_key"}` | Mostra um objetivo oculto |
| `{"decide": "fate", "as": "mercy"}` | Toma uma decisão. Vale só a primeira escolha |
| `{"reward": {"gold": 5}, "id": "ana_gift"}` | Dá uma recompensa, uma só vez para cada `id` |
| `{"set_object": "gate", "to": "open"}` | Muda o estado de um objeto, em qualquer mapa |
| `{"journal": "Texto."}` | Escreve no diário do grupo |
| `{"narrate": "Texto."}` | Narra, com `title`, `wait` e [`voice`](#voz) opcionais |
| `{"mood": "tense"}` | Muda o clima, até o grupo trocar de mapa |
| `{"music": "mystery"}`, `{"ambience": "rain"}` | Troca a [música ou o ambiente](#som), até o grupo trocar de mapa |
| `{"sound": "bell"}` | Toca um [som](#som), uma vez |
| `{"check": "gate_tracks"}` | Pede um teste, se alguém puder fazê-lo agora |
| `{"start_encounter": "wolves"}` | Começa um encontro, se ele ainda não foi superado e o grupo estiver no mapa |
| `{"avoid_encounter": "wolves"}` | Resolve um encontro sem luta, com a recompensa |
| `{"rest": "long", "id": "inn_night"}` | Descansa o grupo, `short` ou `long`, uma só vez para cada `id`. Aceita `meal` |
| `{"open_shop": "smithy"}` | Abre uma [loja](#shops) quando a conversa terminar |
| `{"restock": "smithy"}` | Repõe o estoque |
| `{"open_inn": "tavern"}` | Abre uma [hospedagem](#inns) quando a conversa terminar |
| `{"allow_rest": "short"}` | Libera um descanso além dos limites, no máximo um por dia. O lugar, a comida e o preço continuam valendo |
| `{"take_item": "mill_key"}` | O grupo entrega o item, se o tiver. Aceita `count` |
| `{"pay": 30}` | O grupo paga. Só em uma resposta de conversa que exija esse ouro com a condição `gold` |
| `{"cast": "cure_wounds"}` | Quem responde conjura a magia e gasta o espaço. Só em uma resposta de conversa que a exija com `can_cast` |
| `{"travel": {"map": "village", "entry": "start"}}` | Leva o grupo a outro lugar, de onde cada um estiver, depois que as janelas abertas fecharem |

## Eventos

`when` e `done_when` descrevem um evento da central: o tipo em `event` e os dados que ele
precisa ter. Dados omitidos podem ter qualquer valor.

| `event` | Dados |
| --- | --- |
| `adventure_started` | `campaign` |
| `map_entered` | `map`, `entry` |
| `region_entered` | `region`, `map`, `player` |
| `object_used` | `object`, `kind`, `map`, `player` |
| `object_refused` | Os mesmos: alguém tentou usar um objeto trancado |
| `object_state_changed` | `object`, `state`, `map` |
| `reward_granted` | `source` (o objeto, a missão ou o `id` do efeito), `text`, `gold`, `experience`, `items` |
| `dialogue_started`, `dialogue_ended` | `dialogue`, `npc`, `player` |
| `dialogue_option_chosen` | `dialogue`, `text`, `player` |
| `flag_changed` | `flag`, `value` (`true` ou `false`) |
| `decision_made` | `decision`, `choice` |
| `quest_available`, `quest_started`, `quest_completed`, `quest_failed` | `quest` |
| `objective_revealed`, `objective_completed` | `quest`, `objective` |
| `journal_entry_added` | `text` |
| `narration_started` | `narration`, `title`, `text`: o texto apareceu na tela |
| `narration_ended` | `narration`: o grupo terminou de ler |
| `campaign_ended` | `campaign`, `narration`: o grupo leu o encerramento |
| `mood_changed` | `mood` |
| `check_resolved` | `check`, `passed` (`true` ou `false`), `player` (-1 em um teste em grupo), `results` |
| `encounter_resolved` | `encounter`, `outcome` (`won`, `avoided` ou `fled`) |
| `camp_started`, `camp_ended` | `camp` |
| `rest_started` | `kind` e `source`, o acampamento ou a hospedagem: todos aceitaram |
| `night_disturbed` | `source`, `night`, `interrupts` |
| `heroes_rested` | `kind`, `source`, `healed` |
| `period_changed` | `period`, `day`. Se o grupo dormir por vários períodos, só conta o último |
| `setting_changed` | `from`, `to`: um `setting`, `camp` ou `battle` |
| `item_given` | `item`, `count`, `player`, `to`. -1 é a bolsa do grupo |
| `item_used` | `item`, `player`, `to`, `results` |
| `item_discarded` | `item`, `count`, `player` |
| `equipment_changed` | `item`, `player` |
| `spell_cast` | `spell`, `player`, `slot`, `object` (vazio, se não foi em um objeto), `results`. Só fora da luta |
| `talent_used` | `talent`, `player`, `results`. Só fora da luta |
| `level_gained` | `player`, `name`, `level` |
| `item_bought`, `item_sold` | `shop`, `item`, `count`, `price` em cobre, `player` |
| `dice_rolled` | `request`, `character`, `player`, `purpose`, `expression`, `dice`, `kept`, `rerolled`, `modifier`, `total` |
| `journey_started` | `from`, `to`, `hours`: o grupo partiu pelo mapa da região |
| `road_event_happened` | `road`, `road_event` |

`player` começa em 0. `entry` precisa vir com `map`, `objective`, com `quest`, e `choice`, com
`decision`. `quest_available` só ocorre em missões com `requires`.

## Som

Sem escrever nada, uma campanha já tem trilha: o jogo escolhe a música e os sons do lugar por `setting`, `mood` e
hora, troca para a luta, o acampamento, a vitória e a derrota, e toca os avisos das missões. Os campos abaixo são para
quando a história quer outra coisa. Ela cita nomes do catálogo do jogo, nunca arquivos.

**No mapa e no acampamento**, `sounds` é uma lista. Vale a primeira opção cujas condições forem verdade, para a música
e para o ambiente em separado. Como nas entidades, as condições não podem citar um personagem.

```json
"sounds": [
  {"if": [{"time": "night"}], "ambience": "storm"},
  {"if": [{"quest": "find_key", "is": "completed"}], "music": "triumph"}
]
```

**Nos encontros**, `music` escolhe a música da luta.

**Nos efeitos**, `music` e `ambience` valem até o grupo trocar de mapa. Aceitam `transition`: `smooth`, sem ele; `slow`,
bem devagar; ou `cut`, na hora. Há dois nomes especiais: `"silence"` cala, e `"scene"` devolve o que o jogo escolheria.
Um silêncio depois de uma escolha difícil pode valer mais do que uma música.

```json
"effects": [{"music": "silence", "transition": "slow"}, {"sound": "wolf_howl"}]
```

**Nas narrações que param o grupo**, `music` toca só enquanto elas estão na tela.

A música do final é a da última narração: `music`, um efeito `music` ou um `mood`, como `triumphant` ou `sad`.

| Campo | Nomes |
| --- | --- |
| `music` | `village_day`, `village_night`, `tavern`, `forest`, `mystery`, `cave`, `sorrow`, `road`, `castle`, `camp`, `battle`, `battle_important`, `battle_boss`, `triumph`, e os outros de `data/audio/playlists` |
| `ambience` | `village_day`, `village_night`, `forest_day`, `forest_night`, `road_day`, `road_night`, `indoors`, `tavern`, `cave`, `castle`, `camp_day`, `camp_night`, `rain`, `storm` |
| `sound` | `bell`, `wolf_howl`, `far_thunder`, `crow`, `door_open`, `grate_open`, `shatter`, `fire_light`, `explosion`, e os outros de `data/audio/sounds` |

O mestre pede as mesmas coisas, com os mesmos efeitos, e vê em `soundscape` o que está tocando. Pedir um som nunca muda
a história. Como o áudio escolhe entre tudo isso está em [AUDIO_DESIGN.md](AUDIO_DESIGN.md#quem-escolhe-a-música).

## Conferência

```gdscript
var loader := CampaignLoader.new()
var campaign := loader.load_from("user://campaigns/minha_campanha")
if campaign == null:
	print("\n".join(loader.problems))
print("\n".join(loader.notices))
```

`notices` lista as imagens e gravações citadas que não estão na pasta. Isso não impede de jogar. Já um caminho que sai da
pasta, ou de um formato desconhecido, recusa a campanha.

Qualquer problema recusa a campanha inteira, e cada um diz onde está:

```
npcs/villagers.json[1]: falta o campo 'name'.
quests/find_key.json: JSON inválido perto da linha 4.
maps > village > box: o cenário 'village' não tem o ponto 'moon'.
```

Primeiro é conferido cada arquivo. As ligações entre elementos só são conferidas quando
todos os arquivos estão corretos, então pode surgir uma segunda lista depois da primeira.
