# Formato das campanhas

Uma campanha é uma pasta de arquivos JSON, sem código. Pode ficar em qualquer lugar do
computador; as que vêm com o jogo ficam em `campaigns/`. A referência exata do formato é
`src/campaign/campaign_schema.gd`.

**Situação atual:** a aventura abre o mapa inicial da campanha, com NPCs, diálogos, missões e
diário funcionando. Ainda não aparecem no jogo portas, baús, placas, livros, encontros,
narrações, viagens nem a tela do diário. Para esses, os textos abaixo são o contrato que as
próximas entregas devem cumprir.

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
```

Cada arquivo das subpastas traz um elemento `{ }` ou uma lista deles `[ ]`. O nome do
arquivo é livre: quem identifica o elemento é o campo `id`.

Regras gerais:

- Identificadores têm só letras minúsculas sem acento, números e `_`, e começam por letra.
  Não se repetem no mesmo tipo de elemento. Os de objetos não se repetem na campanha toda.
- Nomes e títulos têm até 40 letras; respostas de diálogo, até 90; os demais textos, até 400.
  Nomes, títulos e respostas não podem ter quebra de linha.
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
      "done_when": {"event": "object_used", "object": "box"}
    }
  ]
}
```

Um exemplo com todos os elementos está em `campaigns/missing_villager`.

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

Toda missão pertence a exatamente um capítulo.

### `maps`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`** | Identificador e nome exibido |
| **`scene`** | Cenário do jogo. Vários mapas podem usar o mesmo |
| `entities` | O que há no mapa |

Cenários disponíveis:

| `scene` | Entradas | Pontos (`spot`) |
| --- | --- | --- |
| `village` | `start` | `plaza_center`, `notice_board`, `plaza_corner`, `forest_gate`, `forest_guard` |

Toda entidade tem **`kind`** e **`spot`**, e pode ter `if`: as condições para estar no mapa,
conferidas quando o grupo chega. Como ninguém age sozinho nesse momento, elas não podem citar
raça, classe ou atributo. Os demais campos dependem do tipo:

| `kind` | Campos |
| --- | --- |
| `npc` | **`npc`** |
| `door` | **`id`**, **`name`**, `to` (`map` e `entry`), `locked`, `effects`. Sem `to`, `locked` é obrigatório |
| `chest` | **`id`**, **`name`**, **`pages`**, `locked`, `effects`, `empty_text` (lido depois da primeira vez) |
| `sign` | **`id`**, **`name`**, **`pages`**, `effects` |
| `book` | **`id`**, **`name`**, **`pages`**, `locked`, `effects` |

- `locked` tem **`text`**, o que se lê ao tentar usar, e `if`. O objeto fica trancado
  enquanto as condições forem verdade; sem `if`, sempre.
- `effects` ocorrem só na primeira vez em que o objeto é usado.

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

Cada fala tem até 5 itens em `options`. Cada um tem **`text`**, `if`, `effects` e `next`.
Sem `next`, a conversa termina. Para ninguém ficar preso, o último começo e ao menos uma
opção de cada fala não podem ter `if`.

### `quests`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`**, **`description`** | Identificador, nome e descrição |
| **`objectives`** | Objetivos, na ordem de exibição |
| `on_complete` | Efeitos ao concluir todos os objetivos obrigatórios |

Cada objetivo tem:

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`text`** | Identificador e texto exibido |
| `after` | Objetivos anteriores que precisam ser concluídos antes |
| `optional` | `true` se a missão puder terminar sem ele |
| `done_when` | Evento que o conclui, se ocorrer com o objetivo já disponível. Sem ele, use o efeito `complete_objective` |
| `effects` | Efeitos ao concluí-lo |

Toda missão precisa de um efeito `start_quest` em algum lugar.

### `encounters`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`name`**, **`description`** | Identificador, nome e descrição |
| **`map`**, **`spot`** | Onde ocorre |
| **`when`**, `if` | Evento que o provoca e condições para isso |
| **`enemies`** | Inimigos: **`name`** e **`count`** |
| `on_victory` | Efeitos de vencer |

O combate ainda não existe. Os atributos dos inimigos serão definidos com ele.

### `narrations`

| Campo | Conteúdo |
| --- | --- |
| **`id`**, **`text`** | Identificador e o que o mestre narra |
| **`when`**, `if` | Evento que a provoca e condições para isso |
| `title` | Título |
| `wait` | `true` para esperar alguém confirmar |
| `repeat` | `true` para narrar todas as vezes, e não só na primeira |

## Condições

`if` é uma lista; todas precisam ser verdade.

| Condição | Verdade quando |
| --- | --- |
| `{"flag": "has_key"}` | A marca existe. Com `"is": false`, quando não existe |
| `{"quest": "find_key", "is": "active"}` | A missão está `inactive`, `active`, `completed` ou `failed` |
| `{"objective": "open_box", "of": "find_key"}` | O objetivo foi concluído. Com `"is": false`, quando não foi |
| `{"race": "elf"}`, `{"class": "mage"}` | O personagem de quem age tem essa raça ou classe |
| `{"attribute": "charisma", "min": 14}` | O atributo dele é ao menos esse. São `strength`, `dexterity`, `constitution`, `intelligence`, `wisdom` e `charisma` |
| `{"any": [ … ]}` | Ao menos uma condição da lista é verdade |
| `{"not": { … }}` | A condição não é verdade |

## Efeitos

| Efeito | O que faz |
| --- | --- |
| `{"set_flag": "has_key"}`, `{"clear_flag": "has_key"}` | Cria ou apaga uma marca |
| `{"start_quest": "find_key"}`, `{"fail_quest": "find_key"}` | Inicia uma missão ou dá uma missão ativa como fracassada. Cada missão só começa uma vez |
| `{"complete_objective": "open_box", "of": "find_key"}` | Conclui um objetivo |
| `{"journal": "Texto."}` | Escreve no diário do grupo |
| `{"narrate": "Texto."}` | Narra, com `title` e `wait` opcionais |
| `{"travel": {"map": "village", "entry": "start"}}` | Leva o grupo a outro lugar |

## Eventos

`when` e `done_when` descrevem um evento da central: o tipo em `event` e os dados que ele
precisa ter. Dados omitidos podem ter qualquer valor.

| `event` | Dados |
| --- | --- |
| `adventure_started` | `campaign` |
| `map_entered` | `map`, `entry` |
| `object_used` | `object`, `kind`, `map`, `player` |
| `dialogue_started`, `dialogue_ended` | `dialogue`, `npc`, `player` |
| `dialogue_option_chosen` | `dialogue`, `text`, `player` |
| `flag_changed` | `flag`, `value` (`true` ou `false`) |
| `quest_started`, `quest_completed`, `quest_failed` | `quest` |
| `objective_completed` | `quest`, `objective` |
| `journal_entry_added` | `text` |

`player` começa em 0. `entry` precisa vir com `map`, e `objective`, com `quest`.

## Conferência

```gdscript
var loader := CampaignLoader.new()
var campaign := loader.load_from("user://campaigns/minha_campanha")
if campaign == null:
	print("\n".join(loader.problems))
```

Qualquer problema recusa a campanha inteira, e cada um diz onde está:

```
npcs/villagers.json[1]: falta o campo 'name'.
quests/find_key.json: JSON inválido perto da linha 4.
maps > village > box: o cenário 'village' não tem o ponto 'moon'.
```

Primeiro é conferido cada arquivo. As ligações entre elementos só são conferidas quando
todos os arquivos estão corretos, então pode surgir uma segunda lista depois da primeira.
