# Sprint 07: magias, talentos e progressão

Registro para retomar o trabalho de onde ele parou. O projeto está em [MAGIC_DESIGN.md](MAGIC_DESIGN.md).

## Situação

| Etapa | Situação |
| --- | --- |
| 07.1 Motor de magias | Pronto: `src/magic` e `src/combat/battle_{magic,spells,zones,weapons,area}.gd` |
| 07.2 Catálogo | Pronto: 45 magias em `data/spells`; as outras 94 dos níveis 0 a 3 em `data/pending_spells.json` |
| 07.3 Efeitos genéricos | Pronto: nenhuma magia tem código próprio |
| 07.4 Classes | Pronto: `data/classes`, `src/talents` e `src/combat/battle_talents.gd` |
| 07.5 Experiência e níveis | Pronto: `src/heroes/level_plan.gd` e a janela de evolução, `GrowthWindow` |
| 07.6 Interface | Pronto: menus e miras da luta, grimório (`GrimoireWindow`, no LB ou Q) e evolução |
| 07.7 Efeitos visuais | Pronto: `src/world/effects/spell_{art,aura,zone}.gd`, `BattleMagicView` e `MapMagic` |
| 07.8 Magias na exploração | Pronto: `PartyMagic`, grimório, `SpellReach` e `MapMagic`, com a luz, as auras e os efeitos no mapa |
| 07.9 Descanso | Pronto: contratos em `Hero`, documentados em MAGIC_DESIGN, RPG_RULES e CAMPANHAS |
| 07.10 Campanha | Pronto: magias em objetos e conversas, auras, pinturas que pedem luz, experiência por descobertas, lutas ajustadas aos níveis 2 e 3 |
| 07.11 Validação | Pronta, com os resultados abaixo |

## Decisões

- As habilidades de classe se chamam **talentos** no código e na tela.
- Os bônus de uma magia ficam em `vitality.boons`, com a origem. É a única fonte, na luta e na exploração.
- A experiência de um encontro é dividida pelo grupo, como nas regras.
- Na luta, as magias são escolhidas pelo espaço que gastam. A descrição completa só aparece a pedido (Y ou J).
- Cada magia diz em `look` o que se vê: um projétil, um acerto, uma área, uma aura e a cor. Uma magia nova com esses
  nomes não precisa de código.
- As escolhas do nível 1 são feitas no começo da aventura, e não na criação: os personagens já gravados não mudam de
  formato. As sugestões vêm marcadas.
- Uma magia só alcança um objeto sem parede nem porta fechada no caminho. Sem isso, ela agiria em uma sala que o grupo
  ainda não abriu.
- `ShelfWindow` é a base da mochila, da loja e do grimório.
- Ninguém do lado inimigo conjura magias ainda.
- O primeiro capítulo leva todos ao nível 2, e o segundo, ao nível 3. Como não dependem de lutas, as quantidades de
  inimigos podem contar com esses níveis.
- As quantidades de inimigos mudaram porque a regra mudou: heróis com magias e talentos são bem mais fortes. A
  tabela está em [COMBAT_DESIGN.md](COMBAT_DESIGN.md#equilíbrio-da-campanha-de-demonstração).
- Para quem joga sozinho, Vado só assiste, e Ruga luta. Os dois juntos eram demais para um herói.

## Validação

| O quê | Resultado |
| --- | --- |
| Testes automatizados | 620, sem falhas, também em um clone novo do repositório |
| Campanha inteira, só com botões, dentro dos testes | De 1 a 4 jogadores; as quatro classes sozinhas; guerreiro e mago, guerreiro e clérigo, ladino e mago, dois guerreiros, dois magos |
| Campanha inteira, fora dos testes | 120 partidas com dados de verdade, 15 composições, as três dificuldades e caminhos sorteados. Todas chegaram a um dos três finais, com todos no nível 3 e de 1.525 a 1.787 de experiência. Em 114, houve testes com sucesso e com falha. Das 316 lutas, 286 vitórias e 30 derrotas, 24 delas no Desafio |
| Lutas sorteadas | 60, do nível 1 ao 5, sem comando recusado nem regra quebrada |
| Telas | Luta, miras, grimório, evolução, luz e auras em 1280×720 e 1920×1080 |
| Personagens gravados | Cópias dos três subiram até o nível 5 na aventura. Os arquivos originais não mudaram |

Não foi testado com controles físicos: os testes simulam os botões.

## Limitações conhecidas

- Nenhum inimigo conjura magias.
- 94 magias dos níveis 0 a 3 esperam efeitos que o motor ainda não tem. O motivo de cada uma está em
  `data/pending_spells.json`.
- Três talentos ficaram de fora, como explica [RPG_RULES.md](RPG_RULES.md#talentos).
- Um grupo muito ferido que insista na mesma luta pode perder várias vezes seguidas: a nova tentativa começa com a
  vida de antes. Há três saídas: voltar e dormir na taverna, usar poções ou baixar a dificuldade na pausa.
- As magias ainda não têm som. Os eventos para isso já existem.

## Último ponto seguro

A etiqueta `v0.6.0`.
