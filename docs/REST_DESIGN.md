# Descanso, acampamento e tempo

As regras vêm do SRD 5.1, p. 87. O que o livro deixa com o mestre está marcado como **nosso**. O formato nas
campanhas está em [CAMPANHAS.md](CAMPANHAS.md).

| Acampamento à noite | Acampamento ao entardecer |
| --- | --- |
| ![](screenshots/camp_night.png) | ![](screenshots/camp_dusk.png) |

| Descanso curto | Descanso longo |
| --- | --- |
| ![](screenshots/rest_short.png) | ![](screenshots/rest_long.png) |

| Quartos da taverna | No meio da noite |
| --- | --- |
| ![](screenshots/inn.png) | ![](screenshots/night_event.png) |

## Descansos

| | Curto | Longo |
| --- | --- | --- |
| Duração | 1 hora | 8 horas de sono. Se não acabaria de manhã, vai até o amanhecer seguinte (**nosso**) |
| Vida | Dados de vida: cada um cura o valor mais a Constituição | Toda |
| Dados de vida | Gastos à escolha de cada jogador | Volta metade do total, ao menos um |
| Espaços de magia | Só a Recuperação Arcana do mago, uma vez por dia | Todos |
| Talentos | Recuperar o Fôlego, Surto de Ação, Canalizar Divindade | Todos |
| Exaustão | | Menos um nível, para quem comeu |
| Pontos temporários | | Acabam |
| Magias preparadas | | Podem mudar até o primeiro espaço gasto |
| Magias em curso | Acabam as de até 1 hora | Acabam todas |

### Limites

| Limite | De onde vem |
| --- | --- |
| Um descanso longo a cada 24 horas | SRD. Conta do fim de um ao fim do outro |
| Doze horas acordado antes da noite seguinte | **Nosso.** Quem acorda às 6h só dorme de novo a partir das 18h |
| É preciso ao menos 1 ponto de vida para começar o longo | SRD |
| Dois descansos curtos entre dois longos. A campanha pode mudar com `short_rests` | **Nosso.** Sem isso, Recuperar o Fôlego curaria sem fim |
| No acampamento, cada noite gasta uma refeição por pessoa | **Nosso.** Sem comida para todos, só o descanso curto. O ouro e a comida são finitos, e a recuperação também |
| Na hospedagem, o preço | Campanha |
| Nada durante uma luta, um encontro pedido, uma conversa ou um teste | Motor |

Um descanso interrompido não dá nada e não gasta comida, ouro nem a vez do dia: o grupo começa de novo.

### Como se escolhe

`RestSession` é um descanso em andamento. Cada jogador vê o próprio herói e só mexe nele.

1. **Ver.** Vida, dados de vida, o que volta e o que cada um vai comer.
2. **Confirmar.** O descanso só começa quando todos os presentes confirmam. Qualquer um pode desistir.
3. **Curto:** cada um rola os dados de vida um a um, vendo cada resultado antes de decidir pelo próximo. O mago
   escolhe que espaços a Recuperação Arcana devolve. Acaba quando todos terminam.
4. **Longo:** a noite passa, e a janela mostra o que cada um recuperou.

Quem está ausente aceita junto com os outros e usa a sugestão.

## Tempo

`Clock` conta os minutos desde a meia-noite do primeiro dia. Ele existe em toda campanha, porque o limite de 24
horas depende dele. O resto é opcional:

| Sem `clock` na campanha | Com `clock` |
| --- | --- |
| O tempo só passa nos descansos e nas esperas | Também passa enquanto o grupo explora |
| Cada mapa mantém a luz do cenário | Os mapas ao ar livre seguem a hora |
| A hora não aparece na tela | A hora aparece no diário, na pausa e no acampamento |

| Período | Horas | Luz ao ar livre |
| --- | --- | --- |
| Manhã | 6h às 12h | Dia |
| Tarde | 12h às 17h | Dia |
| Entardecer | 17h às 20h | Entardecer |
| Noite | 20h às 6h | Noite, com lampiões acesos e uma luz em cada herói |

O relógio para em janelas, lutas e na pausa. A mudança de período publica `period_changed`, e a luz muda aos
poucos. Uma campanha usa a hora com a condição `time` e com o evento. **Nada tem prazo:** nenhuma missão falha
porque o tempo passou, a menos que a campanha escreva isso.

## Acampamento

A campanha define os acampamentos na pasta `camps` e os liga a uma fogueira do mapa. Usar a fogueira acesa leva o
grupo à cena do acampamento: fogo, barracas com as cores dos jogadores, heróis sentados e a luz da hora.

| Ação | O que faz |
| --- | --- |
| Descanso curto, descanso longo | Abrem a `RestSession` |
| Conversar | Conversas que a campanha escreveu para aquele fogo |
| Mochilas | Itens, equipamento e consumíveis, na janela de sempre |
| Magias | Grimório, com as preparadas |
| Diário | O de sempre |
| Esperar | Passa o tempo até o próximo período, sem recuperar nada |
| Salvar | Grava na hora |
| Levantar acampamento | Volta ao mapa, ao lado da fogueira |

O acampamento é recusado, com o motivo, se a condição da campanha não for verdadeira ou se houver um encontro
em curso.

### Noites agitadas

Um acampamento pode ter `nights`: o que pode acontecer durante um descanso longo, cada coisa uma só vez, uma por
noite e só com as condições dela. Se `interrupts` for verdadeiro, o descanso para no meio e o grupo volta ao mapa, para uma luta,
por exemplo. Se não, é só uma história da noite. Sem `nights`, toda noite é tranquila. Não há sorteio.

## Hospedagem

A campanha define as hospedagens na pasta `inns`. Uma conversa abre a janela com o efeito `open_inn`.

- O preço é por pessoa, em peças de cobre. `prices` traz descontos e aumentos, como nas lojas. É assim que uma
  negociação com teste muda a conta.
- `free_if` deixa a noite de graça.
- `meal` inclui o jantar.
- O pagamento e o descanso acontecem juntos, depois que todos confirmam. Se algo impedir o descanso, ninguém
  paga. O limite de 24 horas impede a segunda cobrança.

## Mestre

| O mestre pode | Como |
| --- | --- |
| Saber se o grupo pode descansar | `desk.find_rest_problem(kind)` e o retrato da partida |
| Lembrar o grupo cansado | `desk.advise_rest()`: diz onde dá para descansar neste mapa |
| Narrar o acampamento | Narrações com `camp_started`, `rest_started`, `heroes_rested`, `camp_ended` |
| Pedir um acontecimento da noite | `desk.list_nights()` e `desk.request_night(id)`, só entre os da campanha e só naquela hora |
| Liberar um descanso especial | `desk.allow_rest(kind)` ou o efeito `allow_rest`: um a mais, no máximo um por dia |
| Reagir ao tempo | `period_changed` |
| Pedir um salvamento | `desk.request_save()`: grava quando for seguro |
| Lembrar do que fazia | `save_state()` e `load_state()` |

`ScriptedGameMaster` usa tudo isso. Ele escolhe as noites na ordem da campanha e, quando elas acabam, as que só
acontecem a pedido (`asked`). Lembra o descanso uma vez por dia em cada mapa, depois de uma luta ou quando o
período muda. Pede para salvar ao acampar e a cada período. Quem confere cada pedido é `Resting` ou `SaveKeeper`.

## Som

O acampamento tem música acústica, o fogo que estala, grilos e vento à noite. A taverna tem a dela, com conversa,
lareira e copos. A janela do acampamento deixa a cena à vista e não tem pressa: o grupo pode ficar ali, ouvindo, o
tempo que quiser. O que toca, e quando, vem destes eventos:

| Som | Evento |
| --- | --- |
| Música do lugar: vila, floresta, taverna, casa, caverna | `setting_changed`, com o ambiente do mapa |
| Música e fogueira do acampamento | `setting_changed` com `camp`, `camp_started` e `camp_ended` |
| Música de combate | `setting_changed` com `battle`, `battle_started` e `battle_ended` |
| Clima da cena | `mood_changed` |
| Grilos à noite, pássaros de dia | `period_changed` |
| Fogueira do mapa | `object_state_changed` de uma fogueira |

A história junta tudo isso em `soundscape_changed`, e o áudio passa de uma música a outra aos poucos. O projeto está
em [AUDIO_DESIGN.md](AUDIO_DESIGN.md).
