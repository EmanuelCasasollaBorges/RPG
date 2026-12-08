# Sprint 07: magias, talentos e progressão

Registro para retomar o trabalho de onde ele parou. O projeto está em [MAGIC_DESIGN.md](MAGIC_DESIGN.md).

## Situação

| Etapa | Situação |
| --- | --- |
| 07.1 Motor de magias | Pronto: `src/magic` e `src/combat/battle_{magic,spells,zones,weapons,area}.gd` |
| 07.2 Catálogo | Pronto: 45 magias em `data/spells`; as outras 94 dos níveis 0 a 3 em `data/pending_spells.json` |
| 07.3 Efeitos genéricos | Pronto: nenhuma magia tem código próprio |
| 07.4 Classes | Pronto: `data/classes`, `src/talents` e `src/combat/battle_talents.gd` |
| 07.5 Experiência e níveis | Regras prontas em `src/heroes/level_plan.gd`; falta a janela de evolução |
| 07.6 Interface | Luta pronta: menus, miras, detalhes, espaços e concentração. Faltam o grimório e a evolução |
| 07.7 Efeitos visuais | Luta pronta: `src/world/effects/spell_{art,aura,zone}.gd` e `BattleMagicView` |
| 07.8 Magias na exploração | Regras prontas em `src/heroes/party_magic.gd`; faltam a interface e as luzes no mapa |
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
- Ninguém do lado inimigo conjura magias ainda.

## Último ponto seguro

O último commit. A etiqueta anterior é `v0.5.0`.
