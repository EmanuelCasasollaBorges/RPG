# Magias, habilidades e progressão

Projeto da Sprint 07. As regras vêm do SRD 5.1 (2014), p. 100 a 103 para a conjuração e p. 114 em diante para
as magias.

## Módulos

| Módulo | Responsabilidade |
| --- | --- |
| `src/magic` | Catálogo, em `data/spells`, espaços, preparo e concentração |
| `src/features` | O que cada classe ganha em cada nível, usos e recuperação |
| `src/combat` | Executa os efeitos, com os mesmos dados, defesas e condições dos ataques |
| `src/ui/magic` | Grimório, habilidades e subida de nível |

## Regras

- **Espaços de magia, sem barra de mana.** A tabela da classe diz quantos (p. 16 e 52).
- **Uma magia é uma lista de efeitos genéricos**, como dano, cura, condição, bônus, área, teleporte e luz.
  Uma magia nova é um arquivo novo.
- **Só entra no jogo o que o motor faz certo.** As outras ficam marcadas como pendentes no catálogo, e
  ninguém as vê.
- **Magia com ação bônus:** no mesmo turno, a outra só pode ser um truque com tempo de uma ação (p. 101).
- **Concentração:** uma por vez. Ao sofrer dano, resistência de Constituição contra 10 ou metade do dano, o
  que for maior (p. 102).

## Descanso

Contrato definitivo, com uso limitado até a Sprint 08. `Hero.take_short_rest` e `Hero.take_long_rest` fazem o
que o SRD manda (p. 87). Quem autoriza é a campanha, em pontos definidos, cada um uma vez. Não há recuperação
depois de cada luta.

## Experiência

A tabela do SRD (p. 56). Criaturas, missões, descobertas e soluções pacíficas dão experiência uma só vez, e
todos os heróis recebem a mesma parte. A evolução acontece em uma tela, quando o grupo está livre. O nível e a
experiência são da partida: a ficha gravada não muda.
