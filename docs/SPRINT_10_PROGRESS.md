# Sprint 10: mestre narrador e experiência cinematográfica

Registro de cada etapa. O projeto está em [NARRATION_DESIGN.md](NARRATION_DESIGN.md).

| Etapa | Situação |
| --- | --- |
| 10.0 Preparação | Pronta |
| 10.1 Tecnologia de voz | Pronta: Piper 1.9 e a voz Cadu instalados, com autorização. Licenças conferidas |
| 10.2 Identidade do narrador | Pronta: a variante grave foi aprovada depois de ouvidas as amostras |
| 10.3 Motor de narração | Pronta |
| 10.4 Trilha sonora | Pronta |
| 10.5 Narração contextual | Pronta, por escrito |
| 10.6 Campanhas independentes | Pronta |
| 10.7 Gerador de voz | Pronto. As 53 falas estão gravadas |
| 10.8 Cenas | Pronta |
| 10.9 Introduções e encerramentos | Pronta |
| 10.10 Legendas e acessibilidade | Pronta |
| 10.11 Cooperativo | Pronta |
| 10.12 Salvamento | Pronta |
| 10.13 O sumiço de Téo | Pronta, com voz em todas as falas |
| 10.14 Configurações | Pronta |
| 10.15 Validação | Feita, com a voz de verdade |

**A sprint está concluída** e marcada com a tag `v0.9.0`. As amostras foram ouvidas e aprovadas por quem desenvolve o
jogo. As 53 falas definitivas, feitas com a mesma receita, foram conferidas por programa.

## 10.0 Preparação

- Ponto de partida: tag `v0.8.0`, árvore limpa, 767 testes sem falhas.
- Cinco personagens e uma aventura salvos no computador, com a soma de cada arquivo anotada para conferir no fim.
- A narração já passava por um caminho só: o mestre pede, a história publica, a interface mostra uma por vez. A voz
  entra no fim dele, sem mudar o começo.

## 10.1 Tecnologia de voz

Três tecnologias comparadas pelas páginas dos projetos, com licenças, vozes e tamanhos. A recomendada é o Piper 1.9, com
a voz Cadu. As amostras publicadas foram medidas, não ouvidas.

A instalação foi autorizada em 9 de dezembro de 2026 e fica dentro de `tools/voice`, fora do Git:

| O quê | Tamanho |
| --- | --- |
| `piper-tts` 1.9.0 e as dependências dele, do PyPI, em `.venv` | 184 MB |
| Voz `pt_BR-cadu-medium`, baixada pelo próprio Piper, em `models` | 63 MB |

As licenças foram conferidas nas fontes: gravações e modelo base em CC0, arquivos das vozes em MIT, programa em GPL.
Os áudios gerados podem ir no jogo. Detalhes em [NARRATION_DESIGN.md](NARRATION_DESIGN.md#instalada-e-aprovada).

Ao lado do gerador, em `tools/voice/samples/piper`, fora do Git, ficaram as amostras que o projeto do Piper publica de
quatro vozes do Brasil: Cadu, Jeff, Faber e Edresson. Dizem outro texto, sem os estilos do jogo, e servem para uma
primeira impressão.

## 10.2 Identidade do narrador

Masculina, grave, madura e calma. Oito estilos, que mudam ritmo, pausas, variação e um pouco do tom: o que o Piper faz bem.
Emoção de verdade ele não faz, e o documento diz isso. Nenhuma voz imita alguém conhecido.

### Amostras para avaliação

- **Pronúncia:** as palavras dos 53 textos foram conferidas pelos fonemas. Cinco saíam erradas ("come", "some", "sopa",
  "solta" e "ruivo") e foram corrigidas no arquivo de pronúncia da campanha. As legendas não mudam.
- **Pausas:** o gerador estica a pausa que a voz já faz em cada vírgula e dois-pontos, até o mínimo do estilo, sem
  mudar a entonação. Quando não acha uma pausa clara, não mexe.
- **Ritmo:** a ficha da voz recomenda ruído 0,5 e ritmo 0,333; eu usava 0,6 e 0,75, e passei a seguir a ficha. Medida a
  primeira rodada, a voz falava 5,6 a 6,4 sílabas por segundo fora das pausas, rápido para um narrador. Os estilos
  ficaram cerca de 6% mais lentos, sem passar do ponto em que a voz arrasta.
- **Amostras:** 48 arquivos, 18 MB, fora do Git. Os oito estilos dizem uma fala da campanha e o mesmo texto, em três
  graves. Volume entre -20,3 e -19,1 dB. Feitas em 13 segundos.
- **Player:** `demos/voice_samples`, com teclado, controle ou mouse. Toca pelo caminho do jogo, com a legenda e a música
  abaixando, e liga e desliga o eco do canal da voz sem mexer nos arquivos.
- **Testes:** o gerador passou de 17 para 19 testes, que passam no Python 3.9 e no 3.13. O player tem 4 testes no Godot.

### Aprovação

Em 9 de dezembro de 2026, depois de ouvir as amostras, quem desenvolve o jogo aprovou a voz Cadu na variante grave, com
estes ritmos, pausas e pronúncias, e pediu um eco muito discreto que não atrapalhe a compreensão.

O eco é uma sala pequena no canal `Voice`, com 8% de eco e começo 30 ms depois da voz. Os arquivos ficam sem eco. Medido
no som do jogo com um clique: o eco fica 23,9 dB abaixo do som direto, a clareza dos primeiros 50 ms fica em 25 dB (acima
de 5 dB já é excelente), e o que sobra cai a -45 dB em 100 ms e a -55 dB em 200 ms. É 3,7 dB mais baixo e mais curto que o
eco que se ouvia nas amostras.

## 10.3 e 10.4 Motor e trilha

- `NarrationManager`, o sexto autoload: fila, prioridades, uma voz por vez, sem falas repetidas, pausa, retomada, pulo e
  repetição. O mestre não o alcança. Quem mostra o texto é quem pede a voz.
- A voz é achada pelo texto. Se o texto mudar, a gravação antiga não toca.
- A música abaixa conforme a fala no ar, a cada quadro. Não há o que ficar preso. Ela não para nem recomeça, e o volume do
  jogador é respeitado.

## 10.5, 10.6 e 10.8 Campanhas e cenas

- A campanha define texto, estilo, prioridade, música, redução, gravação própria, legendas, idioma, repetição, pulo e o que
  acontece no fim. Nenhuma história em scripts.
- Uma narração com `shots` vira uma cena: ilustrações, movimento de câmera, fusões, letreiros, música, som e legendas.
- Caminhos que saem da pasta recusam a campanha. Arquivos que faltam são avisos, e o texto aparece.

## 10.7 Gerador

`tools/voice`, só com a biblioteca padrão do Python: `status`, `generate`, `check` e `sample`. Grava uma frase por vez, por
isso as marcas das legendas são reais. Refaz só o que mudou, reconhece arquivos editados à mão e continua de onde parou.
São 19 testes, no Python 3.9 e no 3.13, com uma tecnologia de mentira que grava apitos.

### As falas definitivas

| | |
| --- | --- |
| Falas | 53, com 94 frases, 6,8 minutos ao todo |
| Receita | A das amostras aprovadas: Cadu, tom 0,94, os oito estilos de `narrator.json` |
| Tamanho | 16,9 MB em WAV no repositório; 3,4 MB depois que o Godot importa |
| Volume | De -18,4 a -16,4 LUFS, com mediana de -17,6, tocadas como no jogo, nos dois lados |
| Legendas | As 94 marcas caem em silêncio absoluto, e a voz começa até 40 ms depois de cada uma |

Um teste novo, `test_campaign_voice`, abre a campanha como o jogo abre e confere que cada texto falado acha a voz dele, com
a duração e as frases do índice.

### Voz e música

Medido no som que o jogo produz, gravado pelo próprio Godot, na abertura da campanha:

| O quê | Volume |
| --- | --- |
| Voz | -17,5 LUFS |
| Música e ambiente sem voz | -25,7 LUFS |
| Música e ambiente durante a voz | -31,5 LUFS, 14 dB abaixo dela |
| Tudo junto | -19 LUFS, com pico de -1,3 dB |

**A primeira sílaba.** A voz e a redução da música começavam juntas. No começo de cada tomada, a música ainda estava no
volume cheio e a primeira sílaba saía só 6 a 12 dB acima dela. Agora a voz espera a música e o ambiente abaixarem, no
máximo 0,4 s, e a legenda espera junto. A redução ficou mais rápida, de 36 para 60 dB por segundo, e a espera foi de
0,17 s. Gravada de novo, cada tomada começa com a música já 12 dB abaixo, e a primeira sílaba fica de 16 a 22 dB acima do
fundo. Sem música, ou com ela ainda baixa da fala anterior, a voz não espera. Um teste confere isso, e falha sem a
correção.

## 10.9 a 10.12 e 10.14

- O encerramento mostra o grupo, o tempo, os dias, as missões aceitas, as consequências verdadeiras e os créditos.
- `Story.get_chronicle()` entrega decisões, missões e fichas do fim, para uma campanha futura.
- Pular é voto de todos. As decisões esperam cada um. Controle desconectado não vota nem prende. Duas confirmações juntas
  passam uma tomada só.
- Legendas em três tamanhos. Desligá-las só vale quando há voz para ouvir.
- O diário ganhou a aba Narrações, que conta de novo sem repetir efeitos.
- Opções em Narração, nas configurações e na pausa, gravadas com as outras.

## 10.13 O sumiço de Téo

| | |
| --- | --- |
| Cenas | 11, com 33 tomadas: abertura, dois capítulos, santuário, três decisões, três finais e encerramento |
| Ilustrações | 24, de 1920 por 1080, com 4 MB ao todo |
| Textos falados | 53: 29 em cenas, 16 em faixas, 5 encontros e 3 noites |
| Sem voz de propósito | 1, o aviso da grade, que se repete |

As palavras são as mesmas da `v0.8.0`: um script comparou, letra por letra, cada cena com a narração de que ela veio. O
sino da abertura agora toca na tomada dele. O resumo do fim é novo e só repete o que a história já conta.

## 10.15 Validação

A primeira rodada foi feita antes da voz de verdade: onde se lê "com apitos", os arquivos foram feitos pelo gerador, em
uma cópia do projeto. A segunda, depois das 53 falas, está em [Com a voz de verdade](#com-a-voz-de-verdade).

| O quê | Resultado |
| --- | --- |
| Testes do jogo | 809, sem falhas. Eram 767 na `v0.8.0` |
| Testes do gerador | 17, sem falhas |
| Campanhas inteiras simuladas, com dados de verdade | 360, sem falhas: 96 com um jogador, 168 com dois, 48 com três e 48 com quatro, nas três dificuldades e nos três finais |
| Campanha em sete processos do jogo, fechando e abrindo | Com 1, 2 e 4 jogadores, sem falhas |
| Jogo morto à força, em momentos ao acaso | 20 vezes. Todas reabriram |
| Campanha com apitos em todas as falas | Os 25 testes da campanha, sem falhas |
| Campanha com 66% das vozes, 64% das imagens e 67% dos sons estragados | Os mesmos 25, sem falhas |
| Aventura salva de verdade, da campanha 0.8.0 | Uma cópia abriu no mesmo mapa, com o mesmo diário |
| Personagens e aventura do computador | Iguais aos do começo da sprint, pela soma dos arquivos |
| Memória, com as 11 cenas contadas quatro vezes, com apitos | De 126 a 132 MB, com pico de 141 |
| Vídeo, no mesmo teste | 126 MB na vila, com pico de 150 nas cenas. Volta ao que era |
| Janela de verdade | 1280 por 720 e 1920 por 1080 |
| Cópia limpa do repositório | Importa e passa nos 809 testes |

### Com a voz de verdade

| O quê | Resultado |
| --- | --- |
| Testes do jogo | 815, sem falhas, com as vozes e as cenas da campanha de verdade |
| Testes do gerador | 19, sem falhas |
| Cada texto falado acha a voz dele | 53 de 53, com a duração e as frases do índice |
| Legendas e voz | As 94 marcas em silêncio absoluto; a voz começa até 40 ms depois |
| Primeira sílaba de cada tomada | De 16 a 22 dB acima da música e do ambiente |
| Sem internet | Nenhuma classe de rede no código do jogo. O jogo não usa `tools/voice`: só os arquivos gravados |
| Cópia limpa do repositório, sem o Piper e sem a voz instalados | Importa e passa nos 815 testes, com as vozes. A primeira importação avisa que o tema foi lido antes das letras, como em toda cópia nova; a segunda sai sem erros |
| Aventura salva de verdade | Uma cópia abriu na Floresta dos Lobos, com o mesmo mapa e o mesmo diário, e gravou de novo |
| Personagens do computador | Iguais aos do começo da sprint, pela soma dos arquivos |
| Memória, com as 11 cenas contadas quatro vezes, com a voz | De 118 a 125 MB nas quatro voltas, sem crescer, com pico de 131. Vídeo: 108 MB na vila e pico de 132 nas cenas |

A aventura salva no computador mudou às 12h22 de hoje, numa sessão do jogo aberta na pasta de verdade. Nenhuma ferramenta
desta sprint usa essa pasta. O arquivo abre normalmente, e uma cópia dele foi a usada no teste.

### Defeitos achados e corrigidos

- Uma legenda repetida ficava com a faixa larga demais.
- A primeira sílaba de cada tomada saía com a música ainda no volume cheio. Ver [Voz e música](#voz-e-música).
- Um bloco de fonemas escrito à mão, no arquivo de pronúncia, engolia a vírgula seguinte e a pausa dela.
- O teste dos sons de menu falhava se um pássaro da vila cantasse no mesmo instante. Agora ele ignora o ambiente.
- Sem relação com esta sprint: um morto-vivo expulso tentava atacar se o clérigo que o expulsou já tivesse caído, e o turno
  terminava com um erro no registro. As simulações acharam, e há um teste novo.

### Uma queda do motor, nos testes

Na primeira vez, o teste da cópia limpa parou no meio: o Godot caiu na linha que mistura o áudio, com outros quatro testes
disputando o computador. O relatório do sistema aponta a cópia dos volumes de um som em `AudioServer::_mix_step`. O motor
apaga os volumes antigos dois quadros depois de trocá-los, supondo que a mistura já terminou. Nos testes acelerados, um
quadro dura menos de um milissegundo; no jogo, 16. A explicação vem da leitura do código de máquina, porque a queda não foi
reproduzida. Com o computador livre, os 809 testes foram até o fim nas duas vezes seguintes.

### Limitações

- **As amostras foram ouvidas e aprovadas; as 53 falas definitivas foram conferidas só por programa.** Elas usam a mesma
  receita das amostras, mas uma palavra pode soar estranha em uma fala que não foi conferida de ouvido. O arquivo de
  pronúncia corrige isso sem mudar a legenda.
- O Piper não faz emoção. Os estilos mudam ritmo, pausas, variação e tom.
- O eco é fixo. Não há opção para desligá-lo nas configurações.
- Quando a voz não faz uma pausa clara numa vírgula ou num dois-pontos, o gerador não a estica. Nas amostras, isso
  aconteceu em 7 das 102 pausas pedidas.
- Dentro de uma frase longa, dividida em duas legendas, a passagem é estimada pelas letras.
- Sem marcas, as legendas de uma gravação própria são estimadas.
- As ilustrações são cenas do jogo enquadradas, sem rostos de perto.
- Os controles foram simulados. Nenhum controle físico foi usado nesta sprint.
- As gravações ficam em WAV no repositório, perto de 2,5 MB por minuto. O Godot as reduz a um quinto no jogo.

### Comandos

```sh
godot --path .                                              # o jogo
godot --path . res://demos/voice_samples/voice_samples.tscn # as amostras
godot --headless --path . res://tests/test_runner.tscn      # os testes do jogo
cd tools/voice
.venv/bin/python narrator.py status    # o que falta gravar
.venv/bin/python narrator.py generate  # grava o que falta ou mudou
.venv/bin/python narrator.py check     # confere os arquivos e o índice
.venv/bin/python -m unittest           # os testes do gerador
```
