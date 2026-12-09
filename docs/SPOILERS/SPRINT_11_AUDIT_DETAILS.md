# Auditoria da Sprint 11: detalhes com spoilers

**Contém spoilers de A Mina Perdida.** Complementa o [relatório público](../SPRINT_11_AUDIT.md), que
usa só identificadores. Serve a quem for corrigir a campanha na Sprint 12.

## O dragão

- A palavra "dragão" não aparece em nenhum texto do pacote. A criatura é Orun (`n04`), descrita como
  alada, com chifres de cobre e uma voz que vem do chão.
- Na tela, porém, Orun é um NPC humanoide comum, cadastrado como elfo mago. O texto tenta justificar
  isso ("Meu corpo não cabe na forma em que vocês me conhecerão"), mas o jogador só vê mais um aldeão.
- A presença dela se resume a:
  - um diálogo de 8 nós e cerca de 186 palavras, o maior da campanha, mas ainda curto;
  - duas narrações, `a03` e `a99`;
  - menções soltas em mapas e numa estrada.
- Sugestões que preservam a história:
  - uma representação visual própria, com sprite ou silhueta e uma ilustração de cena, depois de
    verificar a licença;
  - aparições em mais capítulos;
  - pistas anteriores que preparem o encontro com ela;
  - consequências visíveis dos pedidos feitos a ela em `n04`, na fase de proteger as saídas ou
    segurar a corrente.

## O encontro decisivo (`e05`)

- Para duas pessoas, o encontro coloca em campo 1 fanático e 1 zumbi. No modo história, só o fanático.
- Os inimigos também fogem cedo (`flee_at` 23).
- No nível 5, foram 100% de vitórias, em média 1,7 rodada, sem nenhum herói caído.
- O encontro já tem `objects` e `defeat_text`. Dá para usar isso em fases, objetos de cena perigosos,
  reforços e um objetivo que não seja só derrotar todos.

## Luta mais perigosa (`e12`)

- Ogro mais goblin, liberado pela missão lateral `s04` (marca `s04_route`) no capítulo 2.
- No nível 2, a dupla vence 48% das vezes; mago com mago perdeu todas.
- É uma armadilha para quem explora: a recompensa por fazer a lateral é a luta mais letal do jogo.

## Decisões e marcas

- O epílogo usa `d01`, `d02`, `d04`, `d05` e a opção `a` de `d06`, além das marcas de `s09`, `s12`
  e `s16`.
- `d03` não tem efeito posterior. A opção `b` de `d06` não muda nada.
- Marcas gravadas e nunca lidas: `b_trap_safe`, `c_mark`, `s03_done`, `s04_done`, `s05_done`,
  `s11_seen`, `s14_done` e `s18_done`. São ganchos prontos para consequências na Sprint 12.

## Personagens

Palavras de diálogo por NPC, sem contar as opções:

| NPC | Nós | Palavras | | NPC | Nós | Palavras |
|---|---|---|---|---|---|---|
| `n01` | 4 | 94 | | `n14` | 2 | 52 |
| `n02` | 6 | 102 | | `n15` | 2 | 53 |
| `n03` | 4 | 91 | | `n16` | 2 | 51 |
| `n04` | 8 | 186 | | `n17` | 3 | 72 |
| `n05` | 6 | 119 | | `n18` | 3 | 54 |
| `n06` | 5 | 138 | | `n19` | 4 | 83 |
| `n07` | 5 | 92 | | `n20` | 2 | 52 |
| `n08` | 3 | 66 | | `n21` | 4 | 68 |
| `n09` | 3 | 59 | | `n22` | 6 | 112 |
| `n10` | 2 | 42 | | `n23` | 4 | 85 |
| `n11` | 4 | 72 | | `n24` | 4 | 96 |
| `n12` | 2 | 54 | | `n25` | 4 | 88 |
| `n13` | 3 | 66 | | `n26` | 5 | 106 |

Os personagens que conduzem a história principal (`n01` a `n07`) merecem as três camadas propostas
na Sprint 12: apresentação, história pessoal e reação às decisões. É por eles que a expansão deve
começar.
