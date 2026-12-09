# Salvamento

Como uma aventura é gravada, recuperada e retomada. O registro da sprint está em
[SPRINT_08_PROGRESS.md](SPRINT_08_PROGRESS.md), e as regras de descanso, em [REST_DESIGN.md](REST_DESIGN.md).

| Carregar campanha | Reunião do grupo |
| --- | --- |
| ![](screenshots/saves.png) | ![](screenshots/gathering.png) |

## Princípios

- **A aventura tem os seus próprios heróis.** O arquivo leva uma cópia completa de cada ficha. Os arquivos em
  `user://characters` só são lidos ao começar uma campanha nova, e o salvamento nunca escreve neles. Um mesmo
  personagem pode estar em várias aventuras, cada uma com o seu nível e a sua mochila.
- **Guarda-se o que aconteceu, nunca o conteúdo.** Identificadores e estados vão para o arquivo; textos,
  inimigos e mapas continuam na campanha.
- **Só se grava em repouso.** Com uma luta, uma conversa ou uma viagem em curso, não há um estado inteiro para
  guardar. O jogo diz por que não pode e grava assim que puder.
- **Nada é substituído em silêncio.** Um arquivo que não pôde ser lido muda de nome e continua no computador.

## Onde fica

`user://saves`, um arquivo por aventura. Os testes trocam `SaveStore.directory` por outra pasta.

| Arquivo | O que é |
| --- | --- |
| `<id>.save` | O salvamento mais novo |
| `<id>.save.bak` | O anterior, que também era válido |
| `<id>.save.tmp` | Uma gravação interrompida. Se estiver completa, é aproveitada |
| `<id>.save.damaged1` | Um arquivo ilegível que foi posto de lado |

A aventura tem um só ponto de retomada, gravado sozinho ou a pedido. Quem quiser guardar um momento duplica o
salvamento, e as duas cópias seguem separadas.

## Formato

Um arquivo de texto. A primeira linha identifica o formato e traz o SHA-256 de tudo o que vem depois; o resto é
um JSON.

```
RPG2D-SAVE 1 9f2c…
{"format": 1, "id": "…", "saved_at": 1796700000, "campaign": {…}, "summary": {…}, "state": {…}}
```

| Campo | Conteúdo |
| --- | --- |
| `format` | Versão do formato. Uma maior que a do jogo não é aberta |
| `id` | Nome do arquivo, criado no começo da aventura |
| `saved_at`, `played` | Data em segundos desde 1970 e tempo de jogo em segundos |
| `campaign` | `id`, `version` e `name` da campanha |
| `summary` | O que a lista mostra sem abrir a campanha: lugar e capítulo |
| `state.story` | O retrato da `Story`, descrito abaixo |
| `state.party` | Posição de cada herói no mapa e a entrada por onde o grupo chegou |
| `state.master` | O que o mestre precisa lembrar. Cada mestre define o seu |

O retrato da `Story`:

| Pedido | Onde |
| --- | --- |
| Personagens, atributos, perícias, aparência | `heroes.<vaga>.sheet`, no formato da ficha |
| Nível, experiência, talentos e escolhas | `heroes.<vaga>.level`, `experience`, `growth`, `grown_level`, `talent_uses` |
| Vida, temporários, exaustão, condições e bônus | `heroes.<vaga>.vitality` |
| Mochila, equipamento e dados de vida gastos | `heroes.<vaga>.pack`, `equipment`, `spent_hit_dice` |
| Magias, preparadas, espaços e concentração | `heroes.<vaga>.magic` |
| Ouro e bolsa do grupo | `goods` |
| Mapa, clima, dificuldade | `map`, `mood`, `difficulty` |
| Missões e objetivos | `quests`, `announced_quests` |
| Decisões e marcas | `decisions`, `flags` |
| NPCs | Nada próprio: onde cada um está e o que diz depende de marcas, missões, hora e encontros, todos gravados |
| Objetos abertos, usados, destrancados ou encantados | `objects` |
| Inimigos vencidos, evitados ou de quem se fugiu | `encounters` |
| Tesouros e recompensas já entregues | `rewards` e os objetos usados |
| Estoque das lojas | `market` |
| Diário e narrações contadas | `journal`, `told`, `regions` |
| Como a campanha acabou | `ending`, a narração do encerramento. Só existe depois dele |
| Testes e rolagens | `checks`, com todos os testes, e `rolls`, com as últimas 200 rolagens |
| Hora e descansos | `clock`, `resting` |

O JSON não distingue 3 de 3,0. Na leitura, números inteiros voltam a ser inteiros. As chaves mantêm a ordem,
porque o diário mostra as missões na ordem em que começaram.

## Gravação

1. Monta o texto e calcula a soma.
2. Grava em `.tmp` e lê de volta, conferindo a soma.
3. Passa o `.save` atual para `.bak`. Se ele estiver ilegível, vira `.damagedN`, e o `.bak` fica como está.
4. Passa o `.tmp` para `.save`.

Em qualquer instante existe ao menos um arquivo inteiro. Se a energia cair entre os passos 3 e 4, a leitura
encontra o `.tmp` completo.

## Leitura

Procura, nesta ordem, o primeiro arquivo inteiro: `.tmp`, `.save`, `.bak`. Um `.tmp` só existe se a última
gravação foi interrompida e, se estiver inteiro, é o mais novo. Quem diz se um arquivo está inteiro é a soma.

| Situação | O que o jogo faz |
| --- | --- |
| Tudo certo | Abre |
| `.save` danificado, com uma cópia boa | Avisa na lista e abre a cópia. O danificado é posto de lado na próxima gravação |
| Nenhuma cópia boa | Mostra o salvamento como danificado. Só dá para excluir |
| Formato mais novo | "Feito por uma versão mais nova do jogo". Não abre nem muda o arquivo |
| Formato mais antigo | Passa pelas migrações, uma por versão, na memória. O arquivo só muda na próxima gravação |
| Campanha não instalada | Diz qual falta |
| Campanha em outra versão | Confere cada identificador gravado. Se todos ainda existem, abre. Se não, explica o que sumiu |

Depois da soma vem o conteúdo: `SaveFormat` confere campos, tipos e limites, e `SaveChecker` compara os
identificadores com a campanha e os catálogos. Só então a `Story` recebe os dados. Um arquivo editado à mão não
consegue derrubar o jogo.

### Migrações

`SaveFormat.STEPS` tem uma função por versão antiga, que recebe o conteúdo e o devolve na versão seguinte. Para
mudar o formato: aumente `FORMAT`, acrescente o passo e um teste com um arquivo da versão anterior.

## Quando grava

O `SaveKeeper`, no `World`, ouve os eventos e anota que há algo a guardar. Grava quando o grupo está livre.

| Momento pedido | Evento |
| --- | --- |
| Missão concluída | `quest_completed` |
| Fim de um combate | `encounter_resolved` |
| Recompensa | `reward_granted` |
| Mudança de região | `map_entered` |
| Descanso | `heroes_rested` |
| Evolução | `level_gained` |
| Decisão importante | `decision_made` |
| Fim da campanha | `campaign_ended` |
| Pedido do mestre, ao montar o acampamento e a cada período do dia | `save_requested` |

Vários acontecimentos juntos geram uma gravação só. Pela pausa ou pelo acampamento, qualquer jogador grava na
hora. O jogo recusa, com o motivo, durante uma luta, uma conversa, um teste, uma viagem, uma magia em curso ou
uma janela aberta.

## Recompensas e ponto de retorno

- A fila de vozes começa vazia, e a música é a da cena. Nenhuma fala da partida anterior continua.
- Não se salva com uma cena ou janela aberta. Quem fecha o jogo no meio de uma cena volta ao salvamento anterior, de antes
  do acontecimento, e a vê de novo quando ele ocorrer. O que acontece em cada caso está em
  [NARRATION_DESIGN.md](NARRATION_DESIGN.md#salvamento).
- Retomar publica `adventure_resumed`, e não `adventure_started` nem `map_entered`. O ouro inicial, as narrações
  de chegada e os encontros de entrada não se repetem.
- Cada recompensa tem uma origem gravada, e cada baú, a marca de aberto. Aplicá-las de novo não faz nada.
- Quem já estava dentro de uma região ao salvar não chega a ela de novo ao carregar.
- O ponto de retorno de uma luta continua só na memória. Como não se grava durante a luta, o arquivo é sempre de
  antes ou de depois dela, nunca do meio. Voltar ao ponto de retorno devolve também a hora e o histórico.

## Retomar com outros controles

O arquivo não guarda controles. A tela de reunião mostra os heróis da aventura, e cada pessoa escolhe o seu:

- Entra quem aperta o botão de confirmar, com qualquer controle ou com o teclado.
- Esquerda e direita trocam de herói. Um herói ocupado por outra pessoa é pulado.
- A aventura começa com ao menos uma pessoa.

### Jogadores ausentes

O herói de quem não veio **continua no grupo**:

| Situação | O que acontece |
| --- | --- |
| Exploração | Segue o companheiro mais próximo, pelo mesmo caminho |
| Saídas | O grupo não espera por ele |
| Luta | É comandado pelo primeiro jogador presente |
| Teste em grupo | Rola sozinho, depois dos outros |
| Descanso | Gasta dados de vida só se estiver bem ferido |
| Experiência e tesouros | Recebe como todos |
| Subida de nível | **Espera o dono.** As escolhas são permanentes, e só ele as faz |

Quem chegar mais tarde aperta o botão de confirmar em um controle livre e assume o herói na hora. Nenhuma ficha
muda, e ninguém é retirado da aventura.
