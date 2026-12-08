# Magias, talentos e progressão

Projeto da Sprint 07. As regras vêm do SRD 5.1 (2014), p. 100 a 105 para a conjuração, p. 114 em diante para
as magias e p. 15, 24, 39 e 52 para as classes. O jogo chama de **talento** o que o SRD chama de *class
feature*, porque "habilidade" já é outra coisa.

| Mira de uma área | Bola de Fogo |
| --- | --- |
| ![](screenshots/spell_area.png) | ![](screenshots/spell_fireball.png) |

| Grimório | Subida de nível |
| --- | --- |
| ![](screenshots/grimoire.png) | ![](screenshots/level_up.png) |

| Detalhes de uma magia | Luz na caverna |
| --- | --- |
| ![](screenshots/spell_details.png) | ![](screenshots/cave_light.png) |

## Módulos

| Módulo | Responsabilidade |
| --- | --- |
| `data/spells` | As magias. `data/pending_spells.json` lista as que o motor ainda não faz |
| `data/classes` | O que cada classe ganha em cada nível, até o 5 |
| `src/magic` | Catálogo, espaços, preparo, concentração e as contas de uma conjuração |
| `src/talents` | Catálogo dos talentos e usos de cada um |
| `src/rules` | `Boons`, os bônus e penalidades passageiros de uma criatura |
| `src/character_sheet` | `Growth`, as escolhas feitas ao subir de nível |
| `src/heroes` | Descansos, subida de nível e `PartyMagic`, que conjura fora da luta |
| `src/combat` | Conjuração, áreas, zonas e talentos durante a luta |
| `src/ui/magic` | Grimório, talentos e subida de nível |

## Magias

Uma magia é um arquivo com alvo, alcance, teste e uma lista de efeitos genéricos. O motor só conhece os
efeitos; nenhuma magia tem código próprio.

| Efeito | O que faz |
| --- | --- |
| `damage`, `heal`, `temporary` | Dano, cura e pontos temporários, com o que cada espaço maior acrescenta |
| `condition`, `cure` | Impõe uma condição enquanto a magia dura, ou remove uma |
| `grant` | Bônus ou penalidade que dura: armadura, dados em testes, deslocamento, vantagem |
| `sleep` | Adormece quem couber em uma soma de pontos de vida |
| `push`, `teleport` | Empurra o alvo, ou muda quem conjura de lugar |
| `zone` | Área que fica no chão ou acompanha quem conjura |
| `weapon` | Arma que luta sozinha, com a ação bônus |
| `stabilize`, `revive`, `dispel` | Socorre, traz de volta, encerra magias |
| `light`, `sense`, `hand` | Luz, sentir magia e mexer de longe, na exploração |

- **Espaços de magia, sem barra de mana.** A tabela da classe diz quantos.
- **Magia com ação bônus:** no mesmo turno, a outra só pode ser um truque com tempo de uma ação (p. 101).
- **Concentração:** uma por vez. Ao sofrer dano, resistência de Constituição contra 10 ou metade do dano, o
  que for maior (p. 102). Acaba também se quem conjura ficar incapaz.
- **Armadura:** quem veste uma que não domina não conjura (p. 100).
- **Só entra no jogo o que o motor faz certo.**

## Duração

O jogo não conta horas. Cada duração do SRD acaba em um momento que todos veem:

| No SRD | No jogo |
| --- | --- |
| 1 rodada, 1 minuto | Contada em rodadas. Acaba com a luta |
| 10 minutos | Até o fim da próxima luta ou até trocar de mapa |
| 1 hora | Até o próximo descanso |
| 8 horas | Até o próximo descanso longo |

## Adaptações

| Adaptação | Motivo |
| --- | --- |
| Uma área redonda parte do centro de uma casa, e não de uma quina | O cursor anda de casa em casa |
| A interação livre do turno basta para ter a mão livre ao conjurar | O clérigo não precisa guardar a maça a cada cura |
| Escudo só é oferecido quando impede o acerto | A janela não aparece à toa |
| Esculpir Magias protege sozinho os aliados na área, até o limite | Ninguém escolhe queimar um amigo |
| Preservar a Vida reparte sozinho, começando por quem está pior | Evita uma tela de contas no meio da luta |
| Recuperação Arcana devolve sozinha os maiores espaços que couberem | Quase sempre é a melhor escolha |

Nenhum inimigo conjura ainda. Por isso, *Counterspell* está entre as pendentes.

## Fora da luta

- **O grimório** (LB, L1 ou Q) conjura, prepara e descreve as magias e os talentos.
- **Uma luz** é do grupo. Conjurada ou acesa em uma tocha, vale para a condição `light` da campanha.
- **Em um objeto**, a magia precisa de alcance e de caminho livre. Uma parede ou uma porta fechada a impede: sem
  isso, ela agiria em uma sala que o grupo ainda não abriu.
- **Quem decide é a `Story`**, com o que a campanha escreveu no objeto. Nenhuma magia abre uma tranca da
  história, conclui uma missão ou traz um item.
- **Sentir magia** mostra as auras que a campanha pôs nos objetos, enquanto durar a concentração.

O formato das campanhas está em [CAMPANHAS.md](CAMPANHAS.md#magias-em-objetos).

## Som

Cada magia publica `spell_cast`, fora da luta, ou `battle_cast`, durante ela, no instante em que aparece. Um
módulo de áudio só precisa ouvir esses dois eventos e escolher o som pela magia.

## Descanso

Contrato definitivo, com uso limitado até a Sprint 08. `Hero.take_short_rest` e `Hero.take_long_rest` fazem o
que o SRD manda (p. 87): dados de vida, vida, espaços, talentos e exaustão. Quem autoriza é a campanha, em
pontos definidos, cada um uma vez. Não há recuperação depois de cada luta.

| Provisório até a Sprint 08 | Depois |
| --- | --- |
| Só se descansa onde a campanha deixa, uma vez por lugar | O grupo acampa, com comida, vigília e riscos |
| O descanso curto gasta os dados de vida e usa a Recuperação Arcana sozinho | Cada jogador decide |
| As magias preparadas podem mudar depois de um descanso longo, até o primeiro espaço gasto | Durante o acampamento |

## Experiência e níveis

A tabela do SRD (p. 56), do nível 1 ao 5. Criaturas, missões, descobertas e soluções pacíficas dão experiência
uma só vez. A dos inimigos é dividida pelo grupo (a quantidade deles já depende do tamanho do grupo); a das
recompensas é de cada um. A evolução acontece em uma janela, quando o grupo está livre, e todos escolhem ao
mesmo tempo. As escolhas do nível 1, que o SRD põe na criação, abrem a aventura na mesma janela, com uma
sugestão já marcada. O nível, a experiência e as escolhas são da partida: a ficha gravada não muda.
