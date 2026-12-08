# Sprint 09: trilha sonora medieval dinâmica e imersão sonora

Registro de cada etapa. O projeto está em [AUDIO_DESIGN.md](AUDIO_DESIGN.md).

| Etapa | Situação |
| --- | --- |
| 09.0 Preparação | Pronta |
| 09.1 Pesquisa e seleção | Pronta |
| 09.2 Motor de áudio | Pronta |
| 09.3 Trilha dinâmica | Em andamento: falta ligar as telas |
| 09.4 Ambientação | A fazer |
| 09.5 Movimentação e interação | A fazer |
| 09.6 Combate e criaturas | A fazer |
| 09.7 Magias | A fazer |
| 09.8 Dados e interface | A fazer |
| 09.9 Acampamentos e tavernas | A fazer |
| 09.10 Mestre | Em andamento: falta a documentação |
| 09.11 Configurações | A fazer |
| 09.12 O sumiço de Téo | A fazer |
| 09.13 Validação | A fazer |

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
