# Sprint 08: descanso, acampamentos e persistência

Registro para retomar o trabalho de onde ele parou. O projeto está em [SAVE_DESIGN.md](SAVE_DESIGN.md) e
[REST_DESIGN.md](REST_DESIGN.md).

## Situação

| Etapa | Situação |
| --- | --- |
| 08.0 Preparação | Pronta: 620 testes passam em `v0.6.0`, e os quatro arquivos de personagens foram conferidos |
| 08.1 Salvamento completo | Pronta: `SavedAdventure`, `SaveFormat`, `SaveStore`, com testes em `test_saves` |
| 08.2 Segurança | Pronta: `SafeFile` com reserva e conferência, `SaveChecker` contra a campanha instalada |
| 08.3 Automático e manual | Pronta: `SaveKeeper` no mundo e Salvar na pausa, com testes em `test_resume` |
| 08.4 Menu de campanhas | Pronta: menu inicial, salvamentos, campanhas, personagens e configurações |
| 08.5 Reconexão | Pronta: tela de reunião, heróis ausentes que seguem o grupo e voltam a qualquer hora |
| 08.6 Descanso curto | Pronta: `RestSession` e `RestWindow`, com testes em `test_rest` e `test_camp` |
| 08.7 Descanso longo | Pronta: as mesmas peças, com os limites de `Resting` |
| 08.8 Acampamentos | Pronta: `CampSite`, `CampKeeper` e `CampWindow`, com barracas e heróis sentados |
| 08.9 Hospedagem | Pronta: pasta `inns`, efeito `open_inn` e a mesma janela |
| 08.10 Tempo | Pronta: `Clock`, `DayKeeper` e a luz dos mapas, com testes em `test_time` |
| 08.11 Mestre | Pronta: lembra o descanso, escolhe as noites, libera uma pausa a mais e pede salvamentos |
| 08.12 Campanha | Pronta: versão 0.7.0, com acampamento na floresta, quartos na taverna e relógio |
| 08.13 Validação | Pronta, com os resultados abaixo |

## Decisões

- A aventura salva leva os próprios heróis. Os personagens salvos nunca são escritos por ela.
- Só se salva com o grupo livre: nunca no meio de uma luta, de uma conversa ou de uma troca. Quem pede nessa hora
  recebe o motivo, e o automático espera.
- Salvar no acampamento continua ao lado da fogueira, no mapa.
- O herói de quem não veio acompanha o grupo. Na luta, o primeiro jogador presente o comanda. A evolução espera o
  dono, porque as escolhas são permanentes.
- O descanso longo são 8 horas de sono e sempre termina de manhã. Entre uma noite e outra, o grupo passa 12 horas
  acordado, além do limite de um descanso longo por dia das regras.
- São dois descansos curtos entre as noites. A história ou o mestre podem liberar mais, com `allow_rest`.
- O tempo muda a luz, as conversas e as noites. Nenhuma missão tem prazo.
- Quem perde o controle durante um descanso não prende o grupo: o que faltava é encerrado por essa pessoa.
- A campanha diz o que pode acontecer à noite, e o mestre escolhe.

## Validação

| O quê | Resultado |
| --- | --- |
| Testes automatizados | 718, sem falhas, em um clone novo do repositório |
| Campanha inteira, com um processo do jogo por etapa | Com 1, 2, 3 e 4 jogadores, fechando e reabrindo 6 vezes, com os controles trocados a cada volta. Todos no nível 3 |
| Jogo interrompido à força | 47 interrupções em momentos ao acaso, com dois jogadores. Em todas, a aventura reabriu igual ao que foi gravado e pôde ser salva de novo |
| Campanha inteira, sorteada | 120 partidas, 15 composições, as três dificuldades, com descansos, hospedagem e pausas ao acaso. Todas chegaram a um dos três finais, com todos no nível 3 e de 1.500 a 1.824 de experiência. Foram 305 vitórias e 131 derrotas, 113 delas no Desafio. As derrotas estão em 23 partidas, e 51 são de uma só |
| Telas | Menus, reunião, acampamento, descansos, taverna e vila de dia e à noite, de 1 a 4 jogadores, em janela, em 1280×720 e 1920×1080 |
| Fechar e reabrir em janela | Nas duas resoluções, pelo menu, com outros controles |
| Personagens gravados | Cópias dos três jogaram, descansaram, foram salvas e retomadas. Os arquivos originais não mudaram |

Não foi testado com controles físicos: os testes simulam os botões.

## Limitações conhecidas

- Há um só cenário de acampamento. Sentados, os heróis aparecem sem armas, escudo nem capa.
- Um grupo muito ferido que insista na mesma luta pode perder várias vezes seguidas, porque a nova tentativa começa
  com a vida de antes. Na simulação, que sempre insiste, um mago sozinho no Desafio perdeu 51 vezes antes de vencer.
  As saídas são voltar para a entrada e descansar, usar poções ou baixar a dificuldade na pausa.
- Os descansos, o acampamento e a passagem do tempo ainda não têm som. Os eventos para isso já existem.
- Falta comparar a licença do Tiny Swords com o arquivo do autor, como nas sprints anteriores.

## Último ponto seguro

A etiqueta `v0.7.0`.
