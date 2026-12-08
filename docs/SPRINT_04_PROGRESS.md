# Andamento da Sprint 04: motor de regras

Documento de retomada: o que está pronto, o que falta e por quê. Atualizado ao fim de cada etapa.
Para continuar em outra sessão, leia este arquivo, `RPG_RULES.md`, `ARQUITETURA.md` e `git log`.

## Situação

| Etapa | Situação | Commit |
| --- | --- | --- |
| Ponto de partida | 167 testes, tag `v0.2.0` | `4b31100` |
| 04.0 Preparação | Pronta | `docs: plan the rules engine` |
| 04.1 Motor de dados | Pronta: 177 testes | `feat: add the dice engine` |
| 04.2 Atributos e ficha | Pronta: 194 testes | `feat: follow the rules on the character sheet` |
| 04.3 Perícias | Pronta: 200 testes | `feat: add skills and passive scores` |
| 04.4 Testes de habilidade | Pronta: 211 testes | `feat: add checks, saves and contests` |
| 04.5 Interface dos dados | Pronta: 229 testes. O histórico veio com a 04.6 | `feat: show checks with animated dice` |
| 04.6 Mestre e campanhas | Pronta: 254 testes, janela real em 720p e 1080p | `feat: let campaigns ask for checks` |
| 04.7 Cálculos de combate | Pronta: 276 testes. O jogo ainda não os usa | `feat: add combat calculations` |
| 04.8 Campanha de demonstração | Pronta: 280 testes, partidas completas em janela real em 720p e 1080p | `feat: bring checks to the demo campaign` |
| 04.9 Validação e entrega | Pronta: 280 testes, também em um clone limpo | `docs: close sprint 04`, tag `v0.3.0` |

## Regras desta sprint

- Só o SRD 5.1. Nada do SRD 5.2. O PDF consultado é o de <https://www.dndbeyond.com/srd>.
- Um commit por etapa validada. Nada é publicado em repositório remoto.
- O Git não tem identidade configurada: use `git -c user.name=… -c user.email=…`, com a mesma
  autoria do commit `6387acf`, sem mudar a configuração.
- Os personagens salvos em `user://characters` não podem mudar. Os testes gravam em `user://tests`.
- Fora: combate por turnos, inventário, magias completas, rede, IA externa, trilha sonora, voz e
  *Lost Mine of Phandelver*. Não avançar para a Sprint 05.

## Plano técnico

**Três camadas, cada uma com um dono.** O mestre ou um jogador pede um teste; o motor de regras rola e
calcula; a `Story` aplica as consequências escritas na campanha. Nenhuma função aceita um resultado pronto
de fora, então não há como o mestre escolher quem passa.

```
pedido (objeto, conversa, mestre) ─▶ Story ─ confere ─▶ check_requested ─▶ AdventureUi ─▶ CheckWindow
                                                                                              │ rolar
Story ◀─ consequências ─ CheckSession ◀─ resultado ─ D20Test ◀─ DiceRoller ◀──────────────────┘
```

**Módulos novos:** `dice` (expressões, sorteio, histórico) e `rules` (testes, ataques, dano, vida). Nenhum
conhece a interface. O conhecimento sobre a ficha, como perícias e proficiências, fica em
`character_sheet`.

**Resultado antes da animação.** O dado na tela recebe o número já sorteado e só o representa.

**Consequências ao fechar a janela.** O resultado é fixado na rolagem; os efeitos, aplicados quando o
responsável confirma. Senão, o aviso de missão concluída contaria o fim antes de o dado parar.

**Fichas antigas.** A versão 1 continua legível. Ao escolher um herói antigo, o jogador define só as
perícias, e a ficha nova é gravada ao lado, em `<id>.v2.json`. Conferido com uma cópia dos personagens salvos
de verdade; os originais não mudaram.

**Conjunto padrão.** A etapa de atributos já abre com ele distribuído conforme a classe, e esquerda e
direita trocam valores. Assim, não há como avançar com uma distribuição inválida.

**Falha sem beco sem saída.** `CampaignReach` percorre a campanha com todos os testes falhando e recusa a
que não puder ser concluída. `decisive` libera a falha que for um final escrito.

**Histórico no diário.** A aba "Testes" mostra a conta de cada teste, do mais novo para o mais antigo.

**Combate só em contas.** `Attack`, `Vitality`, `Conditions`, `Defenses` e `Initiative` recebem números e
fichas, e devolvem resultados. Não conhecem turnos, mapa nem tela.

**Testes na campanha de demonstração.** Oito, em `checks/story.json`, sem mudar capítulos, missões
secundárias nem finais. Dois testes automatizados jogam a campanha do menu ao fim com todos os dados em 1:

| Teste | Onde | Sucesso | Falha |
| --- | --- | --- | --- |
| Investigação | Restos de carvão, no portão | Descobre quem ia com Téo e tem vantagem com Ivo | Cada um pode tentar uma vez |
| Persuasão | Conversa com Ivo | Ele dá um conselho, que ajuda na floresta | Ele conta o que viu, contrariado, e pede segredo |
| Ferramentas de ladrão | Baú de Téo | Abre sem a chave, e Ivo e Bento reagem | Bento percebe o risco. A chave continua valendo |
| Percepção | Encruzilhada da floresta | Revela a clareira | O clima fica tenso. A placa ainda dá a pista |
| Resistência de Constituição | Cogumelos-da-lua | Nada | Um sonho, que ajuda a ler a inscrição |
| Atletismo | Baú da caverna | Oferendas inteiras | O baú quebra, e sobra pouco |
| Acrobacia em grupo | Grade do santuário | Téo recebe bem o grupo | Todos chegam cobertos de poeira, e Téo reclama |
| Religião | Inscrição do santuário | Libera o terceiro final | Cada um pode tentar uma vez. A clareira também o libera |

## O que cada exigência tem de teste

| Exigência | Suíte |
| --- | --- |
| Expressões, sorteio, histórico, rolagens repetidas | `test_dice` |
| Modificadores, limites, proficiência, vida, armadura, fichas antigas | `test_character_rules` |
| Perícias e valores passivos | `test_skills` |
| Dificuldade, vantagem e desvantagem, 1 e 20 naturais, resistências, grupo, disputa | `test_checks` |
| Ataque, dano, defesas, condições, morte, iniciativa, 1 e 20 naturais nos ataques | `test_combat_math` |
| Quem assume, ajuda e rola; toques simultâneos; controle desconectado | `test_check_session`, `test_check_window` |
| Consequências, novas tentativas, o que o mestre não pode fazer, becos sem saída | `test_story_checks` |
| Objeto, conversa, pausa, viagem e diário, dentro do jogo | `test_check_flow` |
| Campanha inteira, com 1 a 4 jogadores, só com sucessos e só com falhas | `test_demo_campaign` |

**Em janela real**, do menu ao fim da campanha, com controles simulados:

| Jogadores | Janela | Dados |
| --- | --- | --- |
| 1 | 1920 × 1080 | Todos os testes falham |
| 2 | 1280 × 720 | Todos os testes passam |
| 3 | 1280 × 720 | Todos os testes passam, com as missões secundárias |
| 4 | 1920 × 1080 | Todos os testes falham |

**Personagens salvos.** Cópias dos heróis que já existiam, nos formatos antigo e novo, foram lidas pela
versão final. Nenhum arquivo mudou.

## Limitações conhecidas

- Ninguém sobe de nível: a experiência é só registrada, e a tabela de progressão espera as classes completas.
- Vida, dano e condições são calculados, mas nada no jogo fere um herói até existir o combate.
- Não há habilidades de classe nem antecedentes. Cada classe usa um equipamento fixo, até haver inventário.
- A análise de becos sem saída só supõe todos os testes certos ou todos errados. Uma mistura incomum de
  resultados ainda pode prender uma campanha mal escrita.
- O progresso da aventura não é salvo, e com ele os resultados dos testes.
- Os controles foram testados por eventos simulados, não com os aparelhos.
- Antes de publicar o jogo: incluir nele a atribuição do SRD (`RPG_RULES.md`) e confirmar a licença da Tiny
  Swords (`assets/CREDITS.md`).

## Próximo passo

A Sprint 04 termina na tag `v0.3.0`. A Sprint 05 não deve ser iniciada sem pedido. Continuam no plano, com o
encaixe descrito em `ARQUITETURA.md`: combate por turnos, inventário, magias, progressão de nível, salvar a
aventura, jogo em rede, mestre por inteligência artificial, narração por voz, trilha sonora e novas
campanhas.

## Como testar

```sh
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . --quit-after 300000 res://tests/test_runner.tscn
```
