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
| 08.13 Validação | |

## Último ponto seguro

O registro do salvamento, da reconexão e dos menus, com 658 testes passando.
