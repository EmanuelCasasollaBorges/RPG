# Andamento da Sprint 03 (03.4 a 03.8)

Documento de retomada: o que está pronto, o que falta e por quê. Atualizado ao fim de cada etapa.
Para continuar em outra sessão, leia este arquivo, `ARQUITETURA.md` e `git log`.

## Situação

| Etapa | Situação | Commit |
| --- | --- | --- |
| Ponto de partida | 98 testes, tag `v0.1.0` | `6387acf` |
| 03.4 Objetos interativos | Pronta: 114 testes, janela real em 720p e 1080p | `feat: add interactive objects` |
| 03.5 Mapas e interiores | Pronta: 128 testes, janela real em 720p e 1080p | `feat: add map travel and interiors` |
| 03.6 Missões | Pronta: 143 testes, janela real em 720p e 1080p | `feat: expand quests and add the journal` |
| 03.7 Mestre automático | Pronta: 160 testes, janela real em 720p e 1080p | `feat: add the rule-based game master` |
| 03.8 Integração | Pronta: 167 testes, janela real em 720p e 1080p | `feat: complete the demo campaign`, tag `v0.2.0` |

## Regras desta sprint

- Um commit por etapa validada. Nada é publicado em repositório remoto.
- O Git não tem identidade configurada: use `git -c user.name=… -c user.email=…`, com a mesma
  autoria do commit `6387acf`, sem mudar a configuração.
- Os personagens salvos em `user://characters` não podem mudar. Os testes gravam em `user://tests`.
- Nada de combate, dados, magias, inventário, níveis, rede, IA externa, áudio ou *Lost Mine of
  Phandelver*. Não avançar para a Sprint 04.

## Decisões técnicas

**Regras no `story`, desenho no `world`.** O nó do objeto só avisa que alguém o usou e mostra o
estado atual. Quem decide se abre, o que muda e o que acontece é a `Story`, sem cena nenhuma.
Assim o mestre e os jogadores passam pelas mesmas regras, e elas são testadas sem mapa.

**Um só `MapObject` para todos os tipos.** A aparência é uma cena em `world/entities/looks`,
escolhida pela campanha com `look`. Uma aparência nova é só uma cena nova.

**Trancado não é um estado guardado.** É calculado das condições de `locked`, para a tranca e a
história nunca discordarem. As condições podem citar a ficha de quem age; é o ponto em que
entrarão os testes de habilidade.

**Arte dos objetos e interiores:** [LPC Revised](https://github.com/ElizaWy/LPC), OGA-BY 3.0, a
mesma escala e licença dos personagens. Créditos em `assets/CREDITS.md`.

**NPCs em `World/Entities` e objetos em `World/Objects`.** Os dois nós ordenam pela altura.

**Reunião por proximidade, sem votação.** Quem usa a porta chama, e o grupo viaja quando todos
chegam perto (`GroupExit`). Uma confirmação coletiva exigiria uma janela a cada porta.

**Mapas novos em texto, editáveis no Godot.** Foram montados por um roteiro que não faz parte do
projeto; a partir daqui, a cena é a fonte. `test_maps.gd` confere se todo ponto está livre, dentro do
mapa e ao alcance a pé.

**Metas em `goal`, por estado.** A campanha diz o que o grupo precisa alcançar, e a `QuestGoal` olha a
história a cada fato. `done_when` continua para os casos incomuns.

**Verificações antigas que mudaram na 03.6:** quatro esperavam o estado `inactive`, que virou `locked` ou
`available`, e uma, a recompensa sem o campo `text`.

**O mestre só age pela `MasterDesk`.** As regras ficam em `narrations`, na campanha: evento, condições,
texto e efeitos. Um mestre por IA troca só o script do nó `GameMaster`.

**Verificações antigas que mudaram na 03.7:** o pedido de narração ganhou o campo `narration`, e a abertura
da aventura publica também a narração inicial. `open_adventure`, nos testes, passa as narrações de abertura;
`start_adventure` não passa.

**Campanha jogada pelos testes.** `test_demo_campaign.gd` vai do menu à narração final com 1, 2, 3 e 4
jogadores. Os personagens andam de verdade, por um caminho calculado sobre a colisão do mapa, então um
portão que não abre ou um ponto inalcançável reprova o teste.

**Verificações antigas que mudaram na 03.8:** as que descreviam a campanha de demonstração antiga (versão,
número de respostas, encontro). `test_demo_quest_goes_on_after_the_guard` saiu de `test_objects.gd`: o baú
mudou para a ferraria, e `test_closed_ways_stay_closed_until_their_time` confere o mesmo, jogando.

## Limitações conhecidas

- O progresso da aventura não é salvo. A `Story` já guarda só dados simples, prontos para isso.
- Ouro, experiência e itens ficam registrados e aparecem nos avisos, mas não há onde usá-los.
- Os encontros são pedidos pelo mestre, e ninguém os atende. Descansar também não tem efeito.
- Os controles, inclusive os de PlayStation, foram testados por eventos simulados, não com os aparelhos.
- Em 1080p, o zoom afastado deixa os pixels do cenário levemente irregulares.
- Antes de publicar o jogo, é preciso confirmar a licença da Tiny Swords (`assets/CREDITS.md`).

Nenhum defeito conhecido ficou aberto.

## Próximo passo

A Sprint 03 terminou. A Sprint 04 ainda não foi definida e não deve ser iniciada sem pedido.

## Como testar

```sh
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . --quit-after 200000 res://tests/test_runner.tscn
```
