# Narração e cenas

O mestre ganha voz, e os momentos importantes, imagens. Este documento diz como isso funciona, o que cada módulo pode
fazer e por que a voz escolhida é essa. O formato que as campanhas escrevem está em [CAMPANHAS.md](CAMPANHAS.md#narrations).

| Abertura | Descoberta |
| --- | --- |
| ![](screenshots/cinematic_title.png) | ![](screenshots/cinematic.png) |
| Encerramento | O que veio das decisões |
| ![](screenshots/ending.png) | ![](screenshots/ending_consequences.png) |
| Contar de novo, pelo diário | Opções |
| ![](screenshots/journal_tales.png) | ![](screenshots/narration_menu.png) |

## Três jeitos de contar

Tudo continua a ser uma narração da campanha, com `when`, `if`, `after` e `effects`. O que muda é como ela aparece:

| Jeito | Na campanha | Na tela |
| --- | --- | --- |
| Faixa | O comum | Texto embaixo, some sozinho, ninguém para |
| Janela | `"wait": true` | O grupo para e lê |
| Cena | `shots` | Ilustrações, títulos, legendas e música, em tela cheia |

Uma cena não repete o texto da narração: o texto dela **é** o das tomadas, juntas. O diário, o salvamento e o mestre
continuam a ver uma narração como as outras. Um parágrafo pode passar por várias imagens, com `continues`, e chegar
inteiro ao diário.

O mestre também conta a descrição de um encontro, em uma legenda sobre a batalha, uma vez só, e o que acontece na noite,
na janela do descanso.

Nem tudo é contado. Andar, comprar, abrir a mochila e atacar não têm narração, e um aviso que se repete leva
`"off": true`.

```
mestre ─▶ MasterDesk ─▶ Story ─ narration_requested ─▶ AdventureUi ─┬─ NarrationBanner  ─┐
                                                                    ├─ NarrationWindow   ├─▶ NarrationManager ─▶ AudioManager
                                                                    └─ CinematicWindow  ─┘        │
                                                          RestWindow e BattleHud ─────────────────┤
                                                                                          voz da campanha
```

| Módulo | Faz |
| --- | --- |
| `NarrationManager` (autoload), em `narration` | Única porta da voz: acha o arquivo, toca, põe em fila, abaixa a música e marca o tempo das frases |
| `Speech` | Uma fala: frases, posição e fim. Quem mostra o texto a acompanha |
| `VoiceBook` | Índice das vozes de uma campanha, pelo texto |
| `ContentFiles`, em `data` | Confere caminhos e abre imagens e sons da pasta da campanha |
| `NarrationSettings`, em `settings` | Narrador, legendas, tamanho e páginas automáticas |
| `PageVoice`, em `ui` | Liga uma fala às páginas de uma janela ou faixa |
| `GroupVote`, em `ui` | Quem já confirmou e quem falta |
| `SubtitleBox`, em `ui` | Legenda legível da sala |
| `CinematicWindow`, em `ui` | Tomadas, títulos, movimento de câmera, votos para pular |
| `EndingWindow`, em `ui` | Resumo do fim da campanha |

**O mestre pede, e não toca.** Ele não tem acesso ao `NarrationManager`. A voz não publica nada na central de eventos:
se uma campanha pudesse reagir ao fim de uma fala, a história mudaria conforme o computador tivesse a voz ou não. Os
fatos são `narration_started` e `narration_ended`, do texto, que sempre acontecem.

Quem mostra o texto fala com o `NarrationManager` por poucas portas: `say`, que põe na fila; `prepare`, que deixa a fala
parada até um `resume`; `pause`, `stop` e `jump`, para recomeçar de uma frase. Todas recebem ou devolvem a `Speech`, que
diz em que frase está e avisa o fim.

## A voz acompanha o texto

A voz é achada pela soma SHA-256 do texto. Se alguém mudar uma vírgula, a gravação antiga deixa de valer, e a narração
aparece só escrita até ser gerada de novo. O narrador nunca diz uma coisa enquanto a tela mostra outra.

`voice/<idioma>/index.json`, dentro da campanha, é feito pelo gerador:

```json
{
  "format": 1,
  "voice": "cadu",
  "lines": {
    "9f2c…": {"id": "narrations/opening/2", "file": "narrations_opening_2_9f2c41aa.wav", "duration": 5210, "marks": [[0, 0], [2890, 38]]}
  }
}
```

`marks` diz em que milissegundo começa cada frase e em que letra do texto. São marcas reais: o gerador grava uma frase
por vez e as junta, então sabe onde cada uma começa. Quem grava a própria voz aponta o arquivo em `voice.file`. Sem
marcas, o tempo das frases é repartido pelo número de letras, o que é só uma estimativa.

**Sem voz, nada falta.** Arquivo ausente, ilegível, índice estragado ou narrador desligado: a mesma fala corre em
silêncio, com o tempo de leitura, e a legenda aparece.

## Uma voz por vez

- O grupo inteiro ouve uma voz só, qualquer que seja o número de jogadores.
- A mesma fala, pedida duas vezes, é uma fala.
- Uma fala de prioridade maior interrompe a atual, que volta depois, do começo da frase. As outras esperam na fila, por
  prioridade e chegada.
- Quem mostra o texto manda na fala dele: se a janela sai da tela, a fala para; se uma faixa se esconde, a fala espera.
- A pausa do jogo para a voz e o relógio das legendas juntos.
- Ao carregar, sair ou trocar de campanha, a fila é esvaziada.

O relógio da fala é o do jogo, não o da placa de som. Se a placa falhar, as legendas e as cenas seguem até o fim.

## Música durante a voz

| `duck` | Música | Ambiente |
| --- | --- | --- |
| `none` | 0 | 0 |
| `soft` | -6 dB | -3 dB |
| `normal` | -12 dB | -6 dB |
| `deep` | -20 dB | -12 dB |
| `silence` | -60 dB | -24 dB |

A redução vale sobre o volume que o jogador escolheu, desce depressa e volta devagar. A música não para nem recomeça.
Ela é refeita a cada quadro a partir da fala atual, e nunca guardada: se não há voz tocando, não há redução. Nenhuma
interrupção pode deixá-la baixa para sempre.

## Cenas

Cada tomada tem uma imagem, um texto, um título ou tudo junto. A câmera passeia devagar sobre a imagem, de um
enquadramento a outro, e a próxima entra por fusão, pelo preto ou de uma vez. A tomada dura o tempo da voz ou, sem ela,
o de leitura.

| Botão | Faz |
| --- | --- |
| Confirmar | Passa para a próxima tomada |
| Diário (Y, Triângulo, J) | Vota para pular a cena |
| Pausa | Para tudo |

- **Pular é do grupo.** A cena só é pulada quando todos os que estão jogando pedirem. Sozinho, é preciso apertar duas
  vezes.
- **Seguir pode ser de todos.** Com `"then": "everyone"`, a cena espera cada um confirmar antes de devolver o jogo.
- Um controle desconectado não vota nem é esperado.
- Depois de cada tomada, os botões são ignorados por 0,4 segundo. Dois jogadores que confirmam juntos passam uma tomada,
  não duas.
- Uma cena nunca prende ninguém: o tempo passa mesmo sem botão nenhum.
- Com `"skip": false`, ela não pode ser pulada nem apressada. Nenhuma da campanha de demonstração usa isso.
- As imagens são abertas uma por vez, e a anterior sai da memória.
- Um letreiro escurece a imagem atrás dele.

A primeira cena de uma aventura abre antes de o mapa aparecer.

**De novo, pelo diário.** A aba Narrações guarda o que já foi contado, na ordem da campanha. Confirmar conta de novo, com a
mesma voz e as mesmas imagens, sem publicar nada: nenhum efeito se repete.

## Encerramento

Uma narração com `closing` termina a campanha: mostra o grupo, o tempo de jogo, os dias, as missões cumpridas, as
consequências do que foi decidido e os créditos da história. Só aparecem missões que o grupo aceitou e consequências
cujas condições são verdade: o resumo não conta o que ficou por descobrir.

Depois dele a vila continua aberta. A história guarda como acabou (`Story.get_chronicle`): campanha, versão, decisões,
missões e a ficha de cada herói como terminou. É dado simples, pensado para uma campanha futura receber os mesmos
heróis. Os personagens gravados no computador não mudam.

## Salvamento

| Momento | O que acontece |
| --- | --- |
| Carregar | A fila de vozes está vazia, a música é a da cena, e nada do que já foi contado se repete |
| Fechar durante uma cena ou janela | Não se salva com uma janela aberta. Vale o salvamento anterior, de antes do acontecimento, e a cena toca quando ele ocorrer de novo |
| Fechar durante uma faixa | Ela já conta como narrada. O texto fica no diário, na aba Narrações |
| Fechar na abertura | Ainda não há salvamento: a campanha recomeça pela abertura |

## Legendas

- Uma frase por vez, com até duas linhas de tamanho parecido. Uma frase longa é dividida, e o tempo de cada parte, estimado
  pelas letras.
- Três tamanhos: 28, 34 e 42 pixels em uma tela de 720 linhas. Letra clara, com contorno, sobre uma faixa escura.
- Desligar as legendas só vale quando há voz para ouvir. Sem voz, sem volume ou no mudo, elas aparecem.
- As janelas e as faixas sempre mostram o texto inteiro. Com voz, as páginas viram junto com ela, se o jogador quiser.

Nada é dito só em áudio.

## Pastas de campanhas

Imagens e vozes ficam na pasta da campanha, e os caminhos são relativos a ela. `ContentFiles` só aceita letras sem
acento, números, `_`, `-`, `.` e `/`, sem `..`, e só os formatos conhecidos: PNG, JPG e WebP; OGG, MP3 e WAV. Um caminho
que tenta sair da pasta recusa a campanha. Um arquivo que falta é só um aviso: a cena fica com o fundo escuro, e a fala,
com o texto. Arquivos grandes demais também são recusados: 12 MB e 4096 pixels para imagens, 24 MB para sons.

## A voz

### Quem é o narrador

Uma voz masculina, grave, madura e calma, que se aguente ouvir por horas. Não imita ninguém: nem ator, nem pessoa
conhecida.

### Tecnologias comparadas

Consultadas em dezembro de 2026, nas páginas dos próprios projetos. Todas geram os arquivos antes, no computador de quem
desenvolve. O jogo só os toca: não precisa de internet, conta, assinatura nem da própria tecnologia.

| | Piper 1.9 | Kokoro 82M | Qwen3-TTS VoiceDesign |
| --- | --- | --- | --- |
| Programa | GPL-3.0-or-later | Apache 2.0 | Apache 2.0 |
| Vozes masculinas do Brasil | Cadu, Jeff, Faber e Edresson | Alex e Santa | Criadas por uma descrição |
| Origem das vozes | Cadu e Jeff: gravações em CC0, do começo ao fim do treino. Faber: CC0 sobre uma base CC BY 4.0 | Em parte, áudio sintético de serviços fechados | Não detalhada |
| Expressão | Ritmo, pausas e variação | Ritmo | Emoção por instrução escrita |
| Português | Voz treinada com brasileiros | O projeto avisa que fora do inglês o apoio é fraco | Um só "português", sem dizer de onde |
| Tamanho | 35 MB e 63 MB por voz | Cerca de 350 MB, mais as dependências | 2,5 GB ou mais |
| Neste computador (M1, 8 GB) | Mais rápido que a fala | Funciona | No limite da memória |
| macOS e Windows | Sim | Sim | macOS com outro programa |

Ficaram de fora: XTTS-v2 e F5-TTS em português, cujas licenças proíbem uso comercial; as vozes do macOS, cuja licença
não permite distribuir o áudio; e os serviços pagos.

### Recomendação

**Piper, com a voz Cadu.** É a única opção com toda a origem documentada e livre, e a mais leve. A licença GPL é do
programa, não do áudio que ele faz, e o programa não vai no jogo. Nas amostras publicadas pelo projeto, Cadu é a mais
grave das vozes masculinas (tom mediano de 144 Hz, contra 154 de Jeff, 158 de Edresson e 172 de Faber).

O Piper não representa emoções. Os estilos mudam só o que ele faz bem: velocidade, pausas, variação e um pouco do tom.

| Estilo | Como soa |
| --- | --- |
| `calm` | O ritmo de contar história |
| `mystery` | Mais lento, com pausas maiores |
| `suspense` | Lento, com pausas longas e pouca variação |
| `danger` | Mais rápido, pausas curtas |
| `discovery` | Ritmo normal, mais variação |
| `victory` | Um pouco mais rápido, com mais variação |
| `tragedy` | O mais lento, tom mais baixo |
| `ending` | Lento, com pausas de fim de livro |

Se isso não bastar, o gerador aceita outra tecnologia sem mudar o jogo: a voz é só um conjunto de arquivos.

**Situação: à espera de autorização para instalar.** Até lá, o jogo conta tudo por escrito.

## Gerador

`tools/voice` é uma ferramenta de desenvolvimento, em Python, que não vai no jogo. Lê as campanhas, acha o que deve ser
falado, compara com o índice e gera só o que falta ou mudou. Ver [tools/voice/README.md](../tools/voice/README.md).

Uma tecnologia de mentira, `beep`, grava apitos do tamanho das frases. Com ela, o caminho inteiro já foi conferido: as 53
falas da campanha, do gerador ao índice, e do índice à cena.

| Tamanho, medido com os apitos | |
| --- | --- |
| Falas | 53, perto de 7 minutos |
| Arquivos WAV, no repositório | Perto de 17 MB |
| Depois de importados pelo Godot, no jogo | Perto de 3,5 MB |

## Ilustrações

As imagens da campanha de demonstração são montadas com os mapas, as luzes e os personagens do próprio jogo, por
`demos/illustrations`. Cada uma é uma entrada de um JSON: mapa, hora, enquadramento, quem está nela e luzes. Não há imagem
de fora, e mudar a arte do jogo é rodar de novo.

```sh
godot --path . res://demos/illustrations/illustrator.tscn -- missing_villager            # todas
godot --path . res://demos/illustrations/illustrator.tscn -- missing_villager plaza_bell  # só uma
```

São cenas de jogo enquadradas, não pinturas. Uma campanha com ilustrações feitas à mão só troca os arquivos.
