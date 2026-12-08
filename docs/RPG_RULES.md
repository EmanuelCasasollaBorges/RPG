# Regras de RPG

Que regras o jogo usa, de onde vêm e o que foi adaptado. O código fica em `src/dice`, `src/rules`,
`src/character_sheet`, `src/magic` e `src/talents`.

## Fonte e licença

A única referência é o System Reference Document 5.1 (SRD 5.1), na versão em CC BY 4.0, obtido em
<https://www.dndbeyond.com/srd>. O SRD 5.2 tem regras diferentes para as mesmas coisas e **não** é
usado: na dúvida, vale o PDF da versão 5.1. As páginas citadas abaixo são dele.

Atribuição exigida pela licença, no texto que ela pede:

> This work includes material taken from the System Reference Document 5.1 ("SRD 5.1") by Wizards of
> the Coast LLC and available at https://dnd.wizards.com/resources/systems-reference-document. The
> SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License available at
> https://creativecommons.org/licenses/by/4.0/legalcode.

O material foi resumido, traduzido para o português e adaptado a um jogo digital. A licença pede que
não se acrescente nenhuma outra atribuição além dessa. Por isso, o jogo não usa nomes nem marcas da
editora. O texto acima aparece no jogo, em Créditos, no menu principal.

## No jogo

| O mestre pede um teste | Com vantagem, vale o maior dado |
| --- | --- |
| ![](screenshots/check.png) | ![](screenshots/check_success.png) |

| Teste em grupo | Histórico, no diário |
| --- | --- |
| ![](screenshots/check_group.png) | ![](screenshots/journal_checks.png) |

| Criação do herói | Perícias |
| --- | --- |
| ![](screenshots/heroes.png) | ![](screenshots/skills.png) |

## Dados

- D4, D6, D8, D10, D12, D20 e D100, em expressões como `1d20+3`, `2d6+2`, `3d8` e `1d20-1`. `d20` é o
  mesmo que `1d20`.
- Uma expressão tem de 1 a 100 dados de um só tipo e um ajuste de até 1000, para mais ou para menos.

## Atributos

| Regra | Valor | Página |
| --- | --- | --- |
| Modificador | (valor − 10) ÷ 2, arredondado para baixo: de −5, com 1, a +10, com 30 | 76 |
| Limite de um aventureiro | 20 | 76 |
| Bônus de raça | Humano: +1 em tudo. Elfo: Destreza +2, Inteligência +1. Anão: Constituição +2, Sabedoria +1. Halfling: Destreza +2, Carisma +1 | 3 a 5 |

**O SRD 5.1 não diz como gerar os valores iniciais.** As duas formas do jogo são regra da casa:

- **Conjunto padrão:** 15, 14, 13, 12, 10 e 8, um para cada atributo.
- **Compra de pontos:** 27 pontos, de 8 a 15. Até 13, cada ponto do atributo custa 1; 14 e 15 custam 2
  cada.

O conjunto padrão custa exatamente 27 pontos, então é uma das distribuições da compra. Por isso a ficha
não guarda qual das duas foi usada. O bônus de raça é somado depois.

## Nível e proficiência

O bônus de proficiência vai de +2, no nível 1, a +6, no 17 (p. 56). Ele entra uma só vez em cada rolagem,
mesmo que duas regras o concedam (p. 77).

| Nível | Experiência | Proficiência | Espaços de magia de clérigo e mago |
| --- | --- | --- | --- |
| 1 | 0 | +2 | 2 de nível 1 |
| 2 | 300 | +2 | 3 de nível 1 |
| 3 | 900 | +2 | 4 de nível 1, 2 de nível 2 |
| 4 | 2.700 | +2 | 4 de nível 1, 3 de nível 2 |
| 5 | 6.500 | +3 | 4 de nível 1, 3 de nível 2, 2 de nível 3 |

Todos começam no nível 1 e vão até o 5. As tabelas de experiência e de proficiência já vão até o 20; para passar
do 5, faltam os talentos, em `data/classes`, e as magias, em `data/spells`. Não há multiclasse.

## Raças e classes

Os nomes são os do jogo. Cada raça corresponde à única sub-raça que o SRD traz:

| Raça | No SRD | Deslocamento | Traços usados pelo motor |
| --- | --- | --- | --- |
| Humano | Human | 9 m (30 pés) | |
| Elfo | High Elf | 9 m (30 pés) | Proficiência em Percepção; vantagem para resistir a encantamento |
| Anão | Hill Dwarf | 7,5 m (25 pés) | +1 ponto de vida por nível; vantagem para resistir a veneno; resistência a dano de veneno; armadura pesada não o atrasa |
| Halfling | Lightfoot | 7,5 m (25 pés) | Sorte: rola de novo um 1 natural em testes, resistências e ataques; vantagem para resistir a medo |

| Classe | No SRD | Dado de vida | Resistências | Perícias | Armaduras | Armas | Ferramentas |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Guerreiro | Fighter (p. 24) | d10 | Força, Constituição | 2 entre 8 | Todas, escudo | Simples e marciais | |
| Mago | Wizard (p. 52) | d6 | Inteligência, Sabedoria | 2 entre 6 | | Adagas, dardos, fundas, bordões e bestas leves | |
| Ladino | Rogue (p. 39) | d8 | Destreza, Inteligência | 4 entre 11 | Leves | Simples, bestas de mão, espadas longas, rapieiras e espadas curtas | Ferramentas de ladrão |
| Clérigo | Cleric (p. 15) | d8 | Sabedoria, Carisma | 2 entre 5 | Leves, médias, escudo | Simples | |

Os antecedentes, que dariam mais duas perícias, ainda não existem.

### Talentos

O jogo chama de talento o que o SRD chama de *class feature*. Cada classe segue o único caminho que o SRD traz.

| Nível | Guerreiro, Campeão | Ladino, Gatuno | Clérigo, Vida | Mago, Evocação |
| --- | --- | --- | --- | --- |
| 1 | Estilo de Luta, Recuperar o Fôlego | Especialização, Ataque Furtivo | Discípulo da Vida, armaduras pesadas | Grimório, Recuperação Arcana |
| 2 | Surto de Ação | Ação Ardilosa | Expulsar Mortos-Vivos, Preservar a Vida | Esculpir Magias |
| 3 | Crítico Aprimorado | Mãos Rápidas | | |
| 4 | Aumento de Atributo | Aumento de Atributo | Aumento de Atributo | Aumento de Atributo |
| 5 | Ataque Extra | Esquiva Sobrenatural | Destruir Mortos-Vivos | |

Três ficaram de fora, porque o jogo ainda não tem onde usá-los: a gíria dos ladrões (*Thieves' Cant*), escalar
mais depressa (*Second-Story Work*) e copiar evocações pela metade do preço (*Evocation Savant*).

### Magias

45 das 139 magias de clérigo e mago, dos truques ao nível 3. Como funcionam, o que foi adaptado e o que cada
duração virou estão em [MAGIC_DESIGN.md](MAGIC_DESIGN.md). As outras 94 estão em `data/pending_spells.json`, com
o motivo: só entra no jogo a magia que o motor faz do jeito certo.

| Regra | Como funciona | Página |
| --- | --- | --- |
| Dificuldade para resistir | 8 + proficiência + atributo da classe | 16, 53 |
| Ataque com magia | d20 + proficiência + o mesmo atributo | 16, 53 |
| Preparar magias | Atributo + nível, ao menos uma. Troca-se depois de um descanso longo. As do domínio não contam | 16, 53 |
| Espaço maior | Gasta um espaço acima do da magia, para o efeito crescer | 100 |
| Ritual | Sem gastar espaço. O clérigo precisa tê-la preparada; o mago, no grimório | 101 |

### Pontos de vida

No nível 1: o maior valor do dado de vida mais o modificador de Constituição. Nos seguintes: o valor fixo da
classe (a média do dado, arredondada para cima) mais o modificador (p. 56). Regra da casa: cada nível dá ao
menos 1 ponto.

### Classe de armadura

Sem armadura, 10 + Destreza. A armadura leve soma toda a Destreza; a média, até +2; a pesada, nada, nem
quando ela é negativa. O escudo soma 2 (p. 62 a 64).

Cada classe começa com o equipamento inicial do SRD que combina com o desenho dela: cota de malha e escudo
para o guerreiro, brunea e escudo para o clérigo, couro para o ladino e nenhuma armadura para o mago. Disso
vêm duas consequências da tabela de armaduras: o guerreiro e o clérigo começam com desvantagem em
Furtividade, e o guerreiro com Força abaixo de 13 perde 3 m de deslocamento, se não for anão.

Quem veste uma armadura ou um escudo que não domina tem desvantagem em testes, resistências e ataques de
Força e Destreza (p. 62). O resto está em [INVENTORY_DESIGN.md](INVENTORY_DESIGN.md).

## Perícias

| Atributo | Perícias (p. 78) |
| --- | --- |
| Força | Atletismo |
| Destreza | Acrobacia, Furtividade, Prestidigitação |
| Inteligência | Arcanismo, História, Investigação, Natureza, Religião |
| Sabedoria | Intuição, Lidar com Animais, Medicina, Percepção, Sobrevivência |
| Carisma | Atuação, Enganação, Intimidação, Persuasão |

Nenhuma é de Constituição. Uma campanha pode combinar uma perícia com outro atributo, como Força com
Intimidação: é a variante da p. 78.

**Valor passivo** (p. 78): 10 + os modificadores do teste, +5 com vantagem, −5 com desvantagem. A Percepção
passiva é a mais comum, mas vale para qualquer perícia.

## Testes

Um d20 mais os modificadores. Passa quem iguala ou supera a dificuldade (p. 77).

| Dificuldade | |
| --- | --- |
| Muito fácil | 5 |
| Fácil | 10 |
| Média | 15 |
| Difícil | 20 |
| Muito difícil | 25 |
| Quase impossível | 30 |

| Regra | Como funciona | Página |
| --- | --- | --- |
| Vantagem e desvantagem | Rola dois d20 e usa o maior ou o menor. Várias fontes não somam mais dados | 76 |
| As duas ao mesmo tempo | Anulam-se, não importa quantas sejam de cada lado: rola um só d20 | 76 |
| Ajuda | Outro personagem ajuda, e quem lidera tem vantagem. Só ajuda quem poderia tentar sozinho | 79 |
| Teste em grupo | Todos rolam. O grupo passa se ao menos metade passar | 79 |
| Disputa | Vence o maior total. No empate, nada muda | 77 |
| Teste de resistência | Um d20 mais o atributo, e a proficiência se a classe a tiver | 83 |
| Ferramentas | A proficiência em uma ferramenta soma o bônus ao teste que a usa. Para abrir uma fechadura, ela é necessária | 71, 79 |

**1 e 20 naturais** só decidem sozinhos onde o SRD manda:

| Rolagem | 1 natural | 20 natural | Página |
| --- | --- | --- | --- |
| Teste de habilidade, disputa, iniciativa | Nada de especial | Nada de especial | 77, 90 |
| Teste de resistência | Nada de especial | Nada de especial | 83 |
| Ataque | Erra sempre | Acerta sempre, com acerto crítico | 94 |
| Resistência contra a morte | Duas falhas | Recupera 1 ponto de vida | 98 |

## Combate

Turnos, ações, grade e cobertura estão em [COMBAT_DESIGN.md](COMBAT_DESIGN.md). Aqui ficam os cálculos.

| Regra | Como funciona | Página |
| --- | --- | --- |
| Iniciativa | Teste de Destreza. Do maior para o menor | 90 |
| Ataque | d20 + atributo + proficiência, se houver. Acerta se igualar ou superar a classe de armadura | 94 |
| Atributo do ataque | Força de perto e Destreza de longe. Com uma arma ágil, o maior dos dois | 94, 64 |
| Dano | Dados da arma mais o mesmo atributo. Nunca menos que 0 | 96 |
| Golpe desarmado | 1 + Força, contundente. Todos são proficientes | 95 |
| Acerto crítico | Rola o dobro de dados. O modificador entra uma vez | 96 |
| Resistência e vulnerabilidade | Metade, arredondada para baixo, e dobro, aplicados depois dos outros ajustes e nessa ordem. Repetidas não somam. Imunidade zera | 97 |
| Pontos de vida temporários | Somem primeiro. Não se acumulam: fica o maior valor | 98 |
| Cair a 0 | Fica inconsciente. Se o dano que sobrar alcançar o máximo de pontos de vida, morre na hora | 98 |
| Resistência contra a morte | d20 puro contra 10. Três sucessos estabilizam; três falhas matam | 98 |
| Dano a 0 | Uma falha, ou duas se for crítico. Se alcançar o máximo de pontos de vida, morre | 98 |
| Estabilizar | Teste de Sabedoria (Medicina) com dificuldade 10. Continua inconsciente, mas fora de perigo | 98 |
| Inimigos comuns | Morrem ao chegar a 0 | 98 |
| Tipos de dano | Os 13 do SRD | 97 |

### Condições

| Condição (p. 358 e 359) | Testes e ataques de quem a tem | Ataques contra ela | Outros efeitos |
| --- | --- | --- | --- |
| Cegueira | Desvantagem nos ataques | Vantagem | Falha no que depende da visão |
| Surdez | | | Falha no que depende da audição |
| Encanto | | | Não ataca quem a encantou |
| Medo | Desvantagem em testes e ataques, com a causa à vista | | Não se aproxima da causa |
| Envenenamento | Desvantagem em testes e ataques | | |
| Queda | Desvantagem nos ataques | Vantagem de perto, desvantagem de longe | Rasteja ou se levanta |
| Agarrão | | | Deslocamento 0 |
| Imobilização | Desvantagem nos ataques e ao resistir com Destreza | Vantagem | Deslocamento 0 |
| Invisibilidade | Vantagem nos ataques | Desvantagem | |
| Incapacitação | | | Não age |
| Atordoamento | Falha ao resistir com Força e Destreza | Vantagem | Não age nem anda |
| Paralisia | Falha ao resistir com Força e Destreza | Vantagem; de perto, todo acerto é crítico | Não age nem anda |
| Petrificação | Falha ao resistir com Força e Destreza | Vantagem | Não age nem anda. Resiste a todo dano e é imune a veneno |
| Inconsciência | Falha ao resistir com Força e Destreza | Vantagem; de perto, todo acerto é crítico | Não age nem anda, e cai |
| Exaustão | Nível 1: desvantagem em testes. Nível 3: em ataques e resistências | | Nível 2: metade do deslocamento. 4: metade do máximo de vida. 5: deslocamento 0. 6: morte |

Duas fontes da mesma condição não pioram o efeito, mas ela só acaba quando as duas acabam.

`rules` calcula tudo, menos o que depende de lugar ou de turno, como aproximar-se, rastejar, alcance e
cobertura. Isso é do módulo `combat`.

### Descansos

| Descanso (p. 87) | O que devolve |
| --- | --- |
| Curto | Vida, gastando dados de vida: cada um cura o que sair mais a Constituição. Recuperar o Fôlego, Surto de Ação e Canalizar Divindade |
| Longo | Toda a vida, metade dos dados de vida (ao menos um), todos os espaços de magia e talentos e um nível de exaustão |

A Recuperação Arcana do mago age em um descanso curto, uma vez por dia. Onde, quando e a que custo o grupo descansa
está em [REST_DESIGN.md](REST_DESIGN.md), com os limites que são do jogo e não do SRD.

## Adaptações ao formato digital

| Adaptação | Por quê |
| --- | --- |
| Empate de iniciativa: maior Destreza, depois ordem de entrada | O SRD deixa a ordem a cargo da mesa. A escolha precisa ser automática e previsível |
| A Sorte do halfling é automática | Pela regra, ele pode rolar de novo; na prática, ninguém recusa |
| Dos pontos de vida temporários, fica sempre o maior valor | Pela regra, o jogador escolhe |
| A 0, um golpe todo absorvido pelos pontos temporários não conta como falha | O SRD não diz |
| Novas tentativas são definidas em cada teste: nunca, uma por personagem ou livres | O SRD deixa com o mestre |
| O deslocamento da ficha não muda a velocidade no mapa | Todos andam juntos na mesma tela. Ele vale no combate |
| Dois descansos curtos entre dois longos, e uma noite de sono que sempre acaba de manhã | O SRD deixa o ritmo com o mestre. A campanha pode mudar o primeiro número |
| Magias de até 1 hora duram até o próximo descanso, mesmo com o relógio andando | O tempo da exploração corre mais depressa que o da mesa. Uma luz que se apaga no meio do corredor só irritaria |
| Falhar em um teste não pode impedir o fim da história | Uma campanha em que isso aconteça é recusada, a menos que o autor marque o teste como decisivo |
| Quem está sem controle rola sozinho nos testes em grupo, depois dos outros | O grupo não fica preso por causa de um controle desligado |

## Compatibilidade com personagens antigos

Um personagem gravado antes desta versão não tem perícias. O arquivo dele nunca é alterado: ao escolhê-lo,
o jogador define as perícias, e o jogo grava uma cópia ao lado, com a versão no nome. Os dois arquivos
ficam na pasta, e vale o de versão mais alta que puder ser lido.

| Arquivo | Conteúdo |
| --- | --- |
| `<id>.json` | Versão 1, como foi gravada |
| `<id>.v2.json` | Versão 2, com nível, experiência, pontos de vida e perícias |
