# Sprint 10: mestre narrador e experiência cinematográfica

Registro de cada etapa. O projeto está em [NARRATION_DESIGN.md](NARRATION_DESIGN.md).

| Etapa | Situação |
| --- | --- |
| 10.0 Preparação | Pronta |
| 10.1 Tecnologia de voz | Piper 1.9 e a voz Cadu instalados, com autorização. Licenças conferidas |
| 10.2 Identidade do narrador | Amostras dos oito estilos prontas. **À espera de avaliação** |
| 10.3 Motor de narração | Pronta |
| 10.4 Trilha sonora | Pronta |
| 10.5 Narração contextual | Pronta, por escrito |
| 10.6 Campanhas independentes | Pronta |
| 10.7 Gerador de voz | Pronto, com a voz de verdade nas amostras. Falta gravar as 53 falas |
| 10.8 Cenas | Pronta |
| 10.9 Introduções e encerramentos | Pronta |
| 10.10 Legendas e acessibilidade | Pronta |
| 10.11 Cooperativo | Pronta |
| 10.12 Salvamento | Pronta |
| 10.13 O sumiço de Téo | Cenas e textos prontos. **Falta a voz** |
| 10.14 Configurações | Pronta |
| 10.15 Validação | Feita sem a voz. A dela fica para quando existir |

**A sprint não está concluída.** As 53 falas só serão gravadas depois que as amostras forem ouvidas e aprovadas. Até
lá, a tag `v0.9.0` não é criada.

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
Os áudios gerados podem ir no jogo. Detalhes em [NARRATION_DESIGN.md](NARRATION_DESIGN.md#instalada-à-espera-de-quem-ouça).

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
  abaixando, e testa um eco de sala de pedra sem mexer nos arquivos.
- **Testes:** o gerador passou de 17 para 19 testes, que passam no Python 3.9 e no 3.13. O player tem 4 testes no Godot.

Nenhuma pessoa ouviu as amostras. Tudo acima foi medido por programa.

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
São 17 testes, no Python 3.9 e no 3.13, com uma tecnologia de mentira que grava apitos.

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

Tudo sem a voz de verdade. Onde se lê "com apitos", os arquivos foram feitos pelo gerador, em uma cópia do projeto.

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

### Defeitos achados e corrigidos

- Uma legenda repetida ficava com a faixa larga demais.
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

- **A voz ainda não foi ouvida.** Há amostras, mas as 53 falas da campanha não foram gravadas.
- Os estilos foram ajustados por medidas. Velocidade, pausas e tom podem mudar depois de ouvir.
- O Piper não faz emoção. Os estilos mudam ritmo, pausas, variação e tom.
- Dentro de uma frase longa, dividida em duas legendas, a passagem é estimada pelas letras.
- Sem marcas, as legendas de uma gravação própria são estimadas.
- As ilustrações são cenas do jogo enquadradas, sem rostos de perto.
- Os controles foram simulados. Nenhum controle físico foi usado nesta sprint.
- As gravações ficam em WAV no repositório, perto de 2,4 MB por minuto. O Godot as reduz a um quinto no jogo.

### Para terminar a sprint

1. ~~Autorizar a instalação do Piper e da voz.~~ Feito.
2. ~~`narrator.py sample`.~~ Feito. Falta ouvir os oito estilos e ajustar `narrator.json`.
3. Depois da aprovação: `narrator.py generate`, `check` e a importação do Godot.
4. Jogar a campanha ouvindo, medir de novo e atualizar os créditos com a voz.
5. Só então, a tag `v0.9.0`.
