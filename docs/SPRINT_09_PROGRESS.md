# Sprint 09: trilha sonora medieval dinâmica e imersão sonora

Registro de cada etapa. O projeto está em [AUDIO_DESIGN.md](AUDIO_DESIGN.md).

| Etapa | Situação |
| --- | --- |
| 09.0 Preparação | Pronta |
| 09.1 Pesquisa e seleção | Pronta |
| 09.2 Motor de áudio | Pronta |
| 09.3 Trilha dinâmica | Pronta |
| 09.4 Ambientação | Pronta |
| 09.5 Movimentação e interação | Pronta |
| 09.6 Combate e criaturas | Pronta |
| 09.7 Magias | Pronta |
| 09.8 Dados e interface | Pronta |
| 09.9 Acampamentos e tavernas | Pronta |
| 09.10 Mestre | Pronta |
| 09.11 Configurações | Pronta |
| 09.12 O sumiço de Téo | Pronta |
| 09.13 Validação | Em andamento |

## 09.0 Preparação

- Ponto de partida: tag `v0.7.0`, árvore limpa, 718 testes sem falhas.
- Cinco personagens salvos no computador, com a soma de cada arquivo anotada para conferir no fim.
- Os eventos da central já diziam quase tudo o que o som precisa. Falta o que a campanha e o mestre pedem, que entra
  em um evento novo.

## 09.1 Pesquisa e seleção

- Fontes consultadas: OpenGameArt, Kenney, Incompetech e Wikimedia Commons. O Freesound exige conta para baixar, então
  nenhum arquivo veio direto dele.
- Entraram 29 músicas, 11 ambientes contínuos e 313 arquivos de efeitos, de 127 sons.
- Recusados: um pacote de magias com licença diferente entre a página e o arquivo, uma gravação de multidão de origem
  duvidosa e tudo o que pedia compartilhamento igual.
- Os efeitos foram cortados, igualados em volume e convertidos para WAV. Os ambientes tiveram o fim cruzado com o
  começo, para repetir sem emenda. As músicas são os arquivos originais.
- Os motivos de harpa dos avisos são originais, compostos para o jogo e gerados por síntese de corda dedilhada.

## 09.2 Motor de áudio

- `AudioManager` é o quinto autoload. Um som não pode parar quando a tela muda, e um nó de cena pararia.
- Música: duas faixas no máximo na memória, e só durante a passagem de uma para outra.
- Medido com todos os sons tocados quatro vezes e doze trocas de música, em tempo real: a memória para de crescer
  quando cada som já foi aberto uma vez, e as músicas são liberadas.
- Encontrado: ao fechar o jogo com música tocando, o Godot avisava que havia sons ainda abertos. O `AudioManager` agora
  para tudo antes de sair.
- 22 testes novos do motor e 8 do que a campanha e o mestre podem pedir.

## 09.3 a 09.7 Mundo, lutas e magias

- O corpo avisa quando o pé toca o chão, e cada camada de chão dos mapas diz de que é feita. A ponte é de madeira, a
  trilha é de terra e a ferraria é de pedra, sem regra nenhuma no código.
- Fogueiras, lareiras, forja, bigorna, ovelhas, pedras da margem e o rio são fontes colocadas nas cenas. Cinco pontos
  acompanham cada rio.
- `WorldSounds` toca passos, itens, leituras, recompensas e viagens. `BattleSounds` toca a luta a partir do que o motor
  já decidiu: acerto, escudo, armadura ou só o ar.
- Cada uma das 45 magias diz a família de sons dela, e cada criatura, a sua voz. Os ataques das criaturas ganharam o
  nome da arma (`art`). Com ele, um NPC que entra na luta, como Vado, golpeia com a cimitarra na mão, e não mais de mãos
  vazias. Um teste reprova qualquer magia, criatura, arma ou item
  que cite uma família que não existe.

## 09.8 a 09.11 Menus, descanso e volumes

- `MenuSounds`: um som por comando, e só se algo mudou. A primeira ideia, um som em cada botão, tocava dois ou três ao
  mesmo tempo e também quando o jogador errado apertava.
- Os dados soam quando rolam. O 20 e o 1 têm motivos próprios, e o resultado de um teste, outros dois.
- A tela de volumes é a mesma nas configurações e na pausa. Manter a direção apertada repete, o que o Godot não faz com
  os controles.
- O acampamento já deixava o grupo parado na cena, sem pressa. Agora há o que ouvir ali.

## 09.12 O sumiço de Téo

Só campos de som foram acrescentados. Nenhuma fala, missão, encontro ou final mudou.

| Momento | Som |
| --- | --- |
| Abertura e volta de Téo | O sino da praça, que o texto já citava |
| Uivos que o texto já citava | Um uivo |
| Chegada ao santuário | Passa, devagar, para a música de mistério |
| Os três desfechos na caverna | Música lenta, trilha de triunfo ou silêncio |
| Os vigias do salão e o pedágio de Ruga | Músicas de luta importante e de chefe |
| Casa de Téo, depois do fim | A música da vila, no lugar da triste |

O sino não existia na seleção. Foi feito por síntese, com as parciais de um sino de igreja.
