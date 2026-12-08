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
| 07.7 Efeitos visuais | Luta pronta: `src/world/effects/spell_{art,aura,zone}.gd` e `BattleMagicView` |
| 07.8 Magias na exploração | Regras e interface prontas: `PartyMagic`, grimório e `SpellReach`. Faltam as luzes e as auras no mapa |
| 07.9 Descanso | Contratos prontos em `Hero`; falta documentar |
| 07.10 Campanha | Falta mostrar as magias na campanha e refazer o equilíbrio das lutas |
| 07.11 Validação | |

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

## Último ponto seguro

O último commit. A etiqueta anterior é `v0.5.0`.
