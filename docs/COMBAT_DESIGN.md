# Combate tático por turnos

Como o combate funciona, quem faz o quê e onde ele se afasta das regras de papel. As regras vêm do SRD 5.1
(2014), como em [RPG_RULES.md](RPG_RULES.md); os números de página são dele.

| A vez de um herói | Escolha da casa |
| --- | --- |
| ![](screenshots/battle.png) | ![](screenshots/battle_move.png) |

| Na caverna, com quatro heróis | Fim da luta |
| --- | --- |
| ![](screenshots/battle_cave.png) | ![](screenshots/battle_summary.png) |

## Princípios

- **O motor não conhece a tela.** `src/combat` só tem regras, sem nós, e pode ser jogado inteiro por um
  teste. A tela mostra o que o motor já decidiu.
- **Uma só porta.** Jogadores e inimigos agem pelos mesmos comandos, conferidos pelas mesmas regras. A
  inteligência dos inimigos não tem acesso aos dados nem a atalhos.
- **Nada de conta escondida.** Toda rolagem traz os modificadores e o motivo de cada vantagem. A dificuldade
  nunca muda um dado.
- **O mestre pede, o motor resolve, a história aplica.** O combate devolve um resultado; só a `Story` muda a
  narrativa, com o que a campanha escreveu.

## Módulos

| Módulo | Responsabilidade | Depende de |
| --- | --- | --- |
| `src/data` | Ler e conferir JSON a partir de uma descrição de campos. Usado por campanhas e catálogos | nada |
| `src/creatures` | Catálogo de criaturas, em `data/creatures`, independente de campanhas | `data`, `rules` |
| `src/combat` | Máquina de estados, grade, comandos, reações, magias, talentos e inteligência dos inimigos | `rules`, `dice`, `creatures`, `character_sheet`, `magic`, `talents` |
| `src/heroes` | O que muda em um herói durante a partida. Trabalha com uma cópia da ficha | `character_sheet`, `rules` |
| `src/world/battle` | O combate no mapa: grade, figuras, câmera, animações e ponto de retorno | todos |
| `src/ui/battle` | Ordem, menus, prévias, registro e resumo | `combat`, `players`, `input` |

## Máquina de estados

```
PREPARAÇÃO ──start──▶ TURNO ──comando──▶ TURNO
                        │  ▲
         reação possível│  │resposta
                        ▼  │
                      REAÇÃO
TURNO ──vitória, derrota ou retirada──▶ FIM
```

`Battle.execute(comando)` confere o comando, resolve tudo de uma vez e emite fatos em dados simples, como
`moved`, `attacked` e `damaged`. A tela guarda os fatos em uma fila e os anima em ordem. Um comando inválido
devolve o motivo e não muda nada.

Se alguém puder reagir no meio de um movimento, o motor para em `REAÇÃO` até a resposta. Os inimigos
respondem na hora; um jogador escolhe na tela.

### Turno

| Recurso | Regra (p. 90) |
| --- | --- |
| Movimento | O deslocamento, em partes, antes e depois da ação |
| Ação | Uma |
| Ação bônus | Uma, só se algo a conceder |
| Reação | Uma, que volta no começo do próprio turno |

### Comandos

| Comando | Custo | Regra |
| --- | --- | --- |
| `move` | Movimento | Até a casa escolhida, pelo caminho mais barato |
| `stand_up` | Metade do deslocamento | Levantar-se (p. 91) |
| `attack` | Ação | De perto ou à distância (p. 94 e 95) |
| `dodge` | Ação | Esquivar (p. 92) |
| `dash` | Ação | Disparada (p. 92) |
| `disengage` | Ação | Desengajar (p. 92) |
| `help` | Ação | Vantagem no próximo ataque de um aliado contra um inimigo a 1,5 m (p. 92) |
| `hide` | Ação | Esconder-se, contra a Percepção passiva dos inimigos (p. 92) |
| `search` | Ação | Procurar quem está escondido (p. 93) |
| `ready` | Ação | Preparar um ataque para o primeiro inimigo que entrar no alcance (p. 93) |
| `stabilize` | Ação | Medicina, dificuldade 10 (p. 98) |
| `use_object` | Ação | Algo do cenário que a campanha colocou no encontro (p. 93) |
| `use_item` | Ação | Poção, frasco ou kit da mochila |
| `cast` | Ação, ação bônus ou reação | Conjurar uma magia, com o espaço escolhido. Veja [MAGIC_DESIGN.md](MAGIC_DESIGN.md) |
| `weapon` | Ação bônus | Mover a Arma Espiritual e atacar com ela |
| `talent` | Depende do talento | Recuperar o Fôlego, Surto de Ação, Expulsar Mortos-Vivos e Preservar a Vida |
| `wake` | Ação | Acordar um aliado adormecido por magia |
| `extinguish` | Ação | Apagar o fogo de um frasco |
| `swap_shield` | Ação | Vestir ou tirar o escudo |
| `flee` | Nenhum | Sair da luta em uma casa da borda |
| `death_save` | O turno | Único comando de quem está a 0 (p. 98) |
| `end_turn` | | |

Reações: ataque de oportunidade, ataque preparado, a magia Escudo, o estilo Proteção do guerreiro e a Esquiva
Sobrenatural do ladino.

## Grade

Só aparece em combate. O SRD 5.1 descreve distâncias em pés e não traz regras de grade, então estas são
**adaptações nossas**:

| Assunto | Como é aqui |
| --- | --- |
| Casa | 32 pixels do mapa, que valem 5 pés (1,5 m) |
| Diagonal | Custa o mesmo que um passo reto, mas não corta a quina de uma parede |
| Distância | O maior dos dois eixos, entre as casas mais próximas |
| Criatura grande | Ocupa 2×2 casas; enorme, 3×3. O caminho precisa ter a largura dela |
| Arena | Um retângulo em volta do encontro. As casas da borda servem de saída |
| Casas bloqueadas | Calculadas das colisões do próprio mapa, com os NPCs e objetos que estiverem nele |
| Linha de visão | De uma das quinas de quem olha até as quatro do alvo. Vale a melhor quina |
| Cobertura | Conforme quantas das quatro linhas são tapadas, e por quê: ver abaixo |

| O que tapa | Exemplo | Máximo que oferece |
| --- | --- | --- |
| Obstáculo baixo ou outra criatura | Pedra, mesa, um aliado | Meia cobertura: +2 na CA e em Destreza |
| Obstáculo estreito e alto | Tronco, coluna | Três quartos: +5 |
| Parede | Rocha, casa, penhasco | Total: não pode ser alvo |
| Água | Rio | Nenhuma: bloqueia o passo, mas não a vista |

Meia cobertura pede 2 das 4 linhas tapadas; três quartos, 3; total, as 4.

**Terreno difícil** (p. 92) custa o dobro: moitas, cogumelos altos e entulho. A casa de outra criatura também.
Passa-se por um aliado, mas não se para na casa dele. Passa-se por um inimigo dois tamanhos maior ou menor
(p. 92), ou um maior, se for halfling (p. 5).

## Ataques e dano

As contas são as de `Attack`, `D20Test`, `Damage` e `Vitality`, da Sprint 04. O combate acrescenta o que
depende do lugar:

| Situação | Efeito | Página |
| --- | --- | --- |
| Além do alcance normal | Desvantagem. Além do longo, não ataca | 95 |
| Atirar com um inimigo a 1,5 m que possa agir e ver | Desvantagem | 95 |
| Atacar sem ser visto | Vantagem, e o atacante se revela | 94 |
| Alvo que se esquiva e vê o atacante | Desvantagem | 92 |
| Sair do alcance de um inimigo sem desengajar | Ataque de oportunidade, antes de sair | 95 |
| Matilha: outro inimigo do alvo a 1,5 m dele | Vantagem, para quem tem o traço | Criaturas |

## Vida e morte

- A 0, um herói cai, e a luta continua enquanto houver alguém de pé.
- No turno de quem está morrendo, o jogador dele rola a resistência contra a morte.
- Um companheiro pode estabilizar ou curar quem caiu.
- A derrota vem quando nenhum herói está de pé na arena.

### Depois da queda

Estas regras evitam que alguém fique de fora da partida:

| Situação | O que acontece |
| --- | --- |
| Fim de luta com heróis a 0, vivos | Os companheiros os socorrem, e eles acordam com 1 ponto de vida. É a regra de quem está estável (p. 98), com as horas resumidas |
| Vitória com alguém morto | O grupo escolhe: voltar ao instante antes do encontro, ou seguir, com quem morreu a 1 ponto de vida e um nível de exaustão |
| Derrota | Volta ao **ponto de retorno**: a partida como estava antes do encontro, com vida, missões e itens. O grupo escolhe tentar de novo ou recuar até a entrada do mapa. Se mudar a dificuldade na pausa, ela já vale para a nova tentativa |

O ponto de retorno vive só na memória. O salvamento nunca é do meio de uma luta: quem fecha o jogo durante uma
volta ao último momento gravado antes dela. **Nada disso toca nos arquivos dos personagens**: a partida usa uma
cópia da ficha, e os pontos de vida da ficha gravada não mudam.

## Dificuldade

Escolhida na sala ou na pausa, vale a partir do próximo encontro. O dado é sempre o mesmo.

| | História | Aventura | Desafio |
| --- | --- | --- | --- |
| Quantos inimigos | O que a campanha definir em `story` | `count` | O que a campanha definir em `challenge` |
| Alvo | O mais próximo | O melhor para o comportamento dele | O mesmo, e o grupo concentra ataques |
| Quem caiu | Ignorado | Ignorado | Atacado só se ninguém mais estiver ao alcance |
| Fuga dos inimigos | Quando resta metade da força do bando, ou antes | Como a campanha diz | Como a campanha diz |

A campanha define a quantidade para grupos de 1, 2, 3 e 4 jogadores. Nenhum número da criatura muda.

### Fuga do bando

A força que resta é a soma, entre os inimigos presentes, da parte da vida que cada um ainda tem. Quando ela
cai a `flee_at` vezes a quantidade inicial, o bando foge, o que conta como vitória. Assim, até um inimigo
sozinho e ferido desiste. É uma regra nossa: no SRD, o mestre decide.

Quem pensa (humanoides e gigantes com Inteligência 6 ou mais) e não tem por onde sair, ou está com um herói
ao lado, **larga as armas** no próprio turno, com o comando `surrender`: sai da luta, conta como vencido e dá
a experiência. A campanha fica sabendo pela condição `{"encounter": …, "is": "surrendered"}`. Feras, mortos-
vivos e gigantes broncos, como o ogro, não se rendem. Também é uma adaptação: no SRD, a rendição é do mestre.

### Criaturas

O catálogo, em `data/creatures`, tem 17 criaturas do SRD 5.1, com os números do livro: bandido, batedor,
capanga, cultista, acólito, fanático, goblin, hobgoblin, bugbear, orc, ogro, lobo, lobo atroz, worg, rato
gigante, esqueleto e zumbi. Uma folha de desenho serve a várias, com `tint`, a cor, e `scale`, o tamanho.
`demos/creature_gallery` fotografa todas lado a lado.

| Traço | Regra |
| --- | --- |
| `martial_advantage` | Uma vez por turno, 2d6 a mais com uma arma se um aliado capaz de agir estiver ao lado do alvo |
| `undead_fortitude` | Ao cair de vez, teste de Constituição contra 5 mais o dano: se passar, fica com 1 ponto. Dano radiante ou crítico não deixa |
| `pack_tactics`, `nimble_escape`, `keen_senses`, `aggressive`, `metal_armor` | Como antes |

Criaturas com `spellcasting` conjuram como os heróis, pelo mesmo `MagicBrain`, com o nível de conjurador, a
dificuldade, o bônus e os espaços do bloco de estatísticas (`CreatureMagic`). Os espaços voltam a cada luta.
Magias sem efeito na luta digital, como Taumaturgia e Santuário, ficam de fora dos blocos do acólito e do
fanático; Comando também, por não existir no jogo. As que ficam são as do livro.

Ficaram de fora, por enquanto, criaturas cujos poderes o combate ainda não sabe fazer direito: a paralisia do
carniçal precisaria de novos testes a cada turno, e o Aparar do capitão bandido, de uma reação de inimigo.

### Equilíbrio da campanha de demonstração

Porcentagem de vitórias em 30 lutas de cada tipo, sem jogadores: o computador comanda os dois lados, com vida,
magias e talentos cheios, sem poções nem objetos do cenário. Pessoas que combinam jogadas costumam ir melhor, e
quem chega ferido, pior. Na dificuldade História, ninguém ficou abaixo de 96%. Três são guerreiro, ladino e
clérigo; quatro, um de cada classe.

| Luta | Dificuldade | Só guerreiro, ladino, clérigo ou mago | Guerreiro e mago | Guerreiro e clérigo | Ladino e mago | Dois guerreiros | Dois magos | Três | Quatro |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Ratos, nível 2 | Aventura | 100, 100, 100, 100 | 100 | 100 | 100 | 100 | 96 | 100 | 100 |
| | Desafio | 100, 73, 86, 76 | 96 | 93 | 86 | 100 | 90 | 86 | 100 |
| Pedágio, nível 2 | Aventura | 96, 66, 80, 93 | 100 | 100 | 96 | 93 | 93 | 100 | 100 |
| | Desafio | 86, 46, 60, 90 | 96 | 96 | 83 | 90 | 70 | 86 | 100 |
| Lobos, nível 2 | Aventura | 100, 93, 93, 96 | 100 | 100 | 100 | 100 | 96 | 100 | 100 |
| | Desafio | 100, 93, 93, 96 | 96 | 80 | 83 | 76 | 80 | 100 | 96 |
| Vigias, nível 3 | Aventura | 100, 100, 100, 100 | 100 | 100 | 96 | 100 | 96 | 100 | 100 |
| | Desafio | 90, 43, 96, 86 | 96 | 100 | 66 | 100 | 90 | 100 | 100 |

Todas as lutas têm uma saída sem combate, e uma derrota volta para antes delas.

## Inteligência dos inimigos

Regras fixas, sem rede. A cada passo, o `BattleBrain` olha só o que a criatura pode ver, dá nota a cada par de
casa e ataque e escolhe um comando. Se o motor recusar, o turno acaba. Há um limite de comandos por turno,
então nenhum turno fica preso.

| Comportamento | Como luta |
| --- | --- |
| `aggressive` | Vai até o alvo, corre se não alcançar, não teme ataques de oportunidade |
| `defensive` | Guarda o lugar, espera quem chega perto e se esquiva se não puder atacar |
| `stealthy` | Ataca, some e muda de lugar. Prefere quem está sozinho |
| `ranged` | Mantém distância, procura cobertura e só luta de perto se for cercado |

## Encontros na campanha

O formato está em [CAMPANHAS.md](CAMPANHAS.md). Um encontro define criaturas, quantidades, lugares,
surpresa, reforços, objetivo, retirada, recompensas e consequências, e pode ser **evitado** por uma conversa
ou um teste, com a mesma recompensa de quem lutou.

Um NPC pode ser um dos inimigos, com o campo `npc`: durante a luta, o corpo dele no mapa dá lugar ao do
combatente. Em mapas escuros, cada inimigo leva uma luz fraca, para ninguém atacar o que o grupo não vê.

## Descansos

Nada se recupera sozinho depois de uma luta. Os descansos, em acampamentos e hospedagens, estão em
[REST_DESIGN.md](REST_DESIGN.md). Ninguém descansa com um encontro em curso, e um encontro pode começar no meio de
uma noite, se a campanha escrever isso. A hora muda a luz da arena, mas não as regras da luta.

## Cooperação

- Só o dono do personagem da vez comanda. Qualquer um pausa.
- Um controle desligado não perde o turno: o jogo espera e, na volta, tudo está como estava.
- Ninguém controla um personagem a mais. Grupos menores enfrentam menos inimigos.
- As reações são perguntadas ao dono do personagem, mesmo fora do turno dele.

## Som, música e narração

O combate publica fatos na central de eventos no instante em que aparecem na tela: `battle_started`,
`battle_turn_started`, `battle_attacked`, `battle_cast`, `battle_talent_used`, `battle_damaged`,
`battle_healed`, `battle_fallen` e `battle_ended`. Cada golpe soa no quadro do golpe, e o
resultado, quando chega ao alvo: ver [AUDIO_DESIGN.md](AUDIO_DESIGN.md#lutas-e-magias).
