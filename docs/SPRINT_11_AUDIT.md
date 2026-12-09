# Auditoria da Sprint 11: Legends Unwritten

Auditoria técnica, visual, narrativa e funcional do que entrou entre `v0.9.0` e `v0.10.0`
(commits `e7451c2` a `bb08404`). Feita em 9 de dezembro de 2026, sem alterar código, história,
mapas, áudios ou a tag.

**Este documento não tem spoilers.** Missões, encontros, personagens e decisões aparecem só pelos
identificadores do pacote (`q01`, `s04`, `e05`, `n04`, `d03`). Quem precisar dos detalhes da história
para corrigir algo encontra um anexo em [SPOILERS/SPRINT_11_AUDIT_DETAILS.md](SPOILERS/SPRINT_11_AUDIT_DETAILS.md).
Só abra o anexo se não for jogar a campanha.

## Resumo

A Sprint 11 entregou o que foi contado, e a parte técnica é sólida. As afirmações numéricas
conferem, os 856 testes passam e as mudanças no motor são pequenas e coerentes com a arquitetura.
Nas minhas verificações independentes, não houve travamento nem perda de dados.

O problema está na profundidade. A campanha tem a quantidade nominal de mapas, missões e personagens,
mas pouco conteúdo dentro de cada um:

- **Duração.** A estimativa é de 3 a 5 horas pelo caminho direto e de 5 a 8 horas completa, contra a
  meta de 15 a 25.
- **Mapas.** Saem de um gerador de modelos e ficam muito abaixo dos mapas feitos à mão de *O Sumiço de Téo*.
- **Diálogos.** Cada personagem tem, em média, cerca de 80 palavras de diálogo.
- **Dificuldade.** A curva está invertida: a luta mais perigosa é opcional e fica no começo, e o
  encontro decisivo é o mais fácil.

**Nota geral: 5,3 de 10.** O motor está maduro para uma primeira sessão de teste com duas pessoas. A
campanha ainda não é a "primeira grande campanha" pedida.

## 1. Método

| Verificação | Como foi feita |
|---|---|
| Diferenças `v0.9.0..v0.10.0` | Leitura de cerca de 73 arquivos do motor e dos testes, e do pacote `campaigns/original_mine` inteiro |
| Suíte completa | `godot --headless` sobre `bb08404`: **856 testes, 0 falhas, 0 erros**. Em `v0.9.0`, eram 815 |
| Conteúdo | Contagem e leitura de todos os JSON do pacote; comparação com `missing_villager` |
| Combate | **640 lutas simuladas** por uma suíte temporária minha (detalhes na seção 6) |
| Situações inesperadas | Suíte temporária: gravação recusada com janela aberta, gravação no meio da campanha, retomada pelo disco |
| Telas | Captura em janela real, 1280×720 e 1920×1080: menu, abertura, primeiro mapa com dica, mapa da região, diário, pausa, dicas, luta |
| Mapas | Renderização dos 28 mapas pelo `demos/map_preview`, comparada com os 7 de *O Sumiço de Téo* |
| Som | `narrator.py status` e `check` (somente leitura), 19 testes Python, análise de nível e formato das faixas |
| Vazamentos | Execução detalhada (`--verbose`) do jogo em janela, fora do executor de testes |

As execuções em janela usaram um perfil de usuário isolado e temporário, apagado ao final. As suítes
temporárias rodaram pelo executor de testes, que desvia personagens e salvamentos para uma pasta
própria. Também foram apagadas. Nenhuma fala foi regenerada.

**O que não foi medido:** sessão humana, escuta humana, leitura em TV a distância e controles físicos.
Nenhum número abaixo vem de jogadores reais.

## 2. Conferência das afirmações

| Afirmação | Resultado |
|---|---|
| 5 capítulos | Confere. As missões principais e laterais se dividem em 4, 6, 6, 7 e 2 |
| 28 mapas | Confere. Todos carregam e são construídos. Qualidade na seção 5 |
| 26 NPCs | Confere. Média de 3,7 nós de diálogo e cerca de 80 palavras cada |
| 25 missões | Confere: 7 principais e 18 laterais |
| 15 encontros | Confere: `e01` e `e04` a `e17` |
| 40 narrações | São 40 faixas de voz (5,5 min), distribuídas em 15 narrações |
| 3 ilustrações | Confere. Boas e coerentes com o estilo |
| Níveis 1 a 5 | Confere. O nível 5 chega ao fim do capítulo 4 só com as missões principais |
| 856 testes | Confere |
| 13 grupos simulados até o fim | Confere, com uma ressalva: o percurso fecha os encontros como vencidos, sem lutar. Valida a progressão, não o combate |
| 10 duplas | Confere no percurso. Na matriz de combate, entram só 3 encontros |
| 39 simulações táticas | Confere: 3 encontros × 13 grupos, 38 vitórias. A asserção só exige mais vitórias que grupos, o que é fraco demais para medir balanceamento |
| 120 FPS | Confere em janela num Apple M1: medi 117 a 120 FPS em 720p e 1080p, com 141 a 186 MB de memória estática |

O relatório da Sprint 11 é honesto num ponto importante: ele diz que 15 a 25 horas é uma meta
de ritmo, ainda não medida em sessão humana.

## 3. Narrativa

### Pontos fortes

- **Identidade própria.** A premissa é original, com um conflito de base comunitária e uma
  região coerente: nomes, geografia e toponímia combinam entre si.
- **Prosa cuidada.** O texto é evocativo e não copia fórmulas de aventura pronta.
- **Votação em grupo.** As decisões em grupo (`group_vote`) servem bem ao jogo cooperativo.
- **Diálogos condicionais.** Alguns diálogos mudam conforme missões de outros capítulos (`n06`, por exemplo).
- **Epílogo com consequências.** O epílogo reflete decisões e missões laterais do grupo.

### Problemas

| Problema | Detalhe |
|---|---|
| Texto elíptico demais | A narração prefere imagens a informação. Muitas vezes o grupo não sabe o que está em jogo nem por que deve se importar. A motivação inicial dos heróis é fraca |
| Personagens rasos | Os 26 NPCs têm entre 2 e 8 nós e frases de uma ou duas linhas. Nenhum tem história pessoal, nenhum acompanha o grupo, e quase nenhum reage ao que o grupo fez antes |
| Pouca tensão | Nos capítulos 1 a 3, o grupo raramente sente que algo urgente está em jogo |
| Laterais abstratas | Muitas missões laterais são de mediação ou burocracia, resolvidas em 1 ou 2 objetivos, sem cena marcante |
| Mistérios | Existem, mas são resolvidos por objeto ou conversa direta. Não há pista que o grupo precise juntar |
| O dragão | Pesa menos na campanha do que a proposta promete. Detalhes só no anexo |
| Decisões sem efeito | `d03` não tem efeito posterior, e a opção `b` de `d06` não é usada no epílogo |
| Marcas sem uso | Oito marcas são gravadas e nunca lidas: `b_trap_safe`, `c_mark`, `s03_done`, `s04_done`, `s05_done`, `s11_seen`, `s14_done`, `s18_done` |

### Volume de texto

Comparação com *O Sumiço de Téo*, uma demonstração de 7 mapas:

| | A Mina Perdida | O Sumiço de Téo |
|---|---|---|
| Palavras no pacote | ~9.560 | ~7.760 |
| Palavras de diálogo | ~2.700 | ~2.790 |
| Nós de diálogo | 100 | 98 |
| Opções de resposta | 54 | 93 |
| Palavras de narração | ~895 | ~1.263 |
| Testes de perícia | 10 | 14 |

Com quatro vezes mais mapas, a campanha tem praticamente o mesmo diálogo da demonstração e
menos escolhas.

## 4. Duração estimada

A estimativa vem do conteúdo medido, não de uma sessão. Considera duas pessoas jogando pela
primeira vez numa TV.

| Parte | Caminho direto | Campanha completa |
|---|---|---|
| Leitura e conversa: 9.560 palavras, 5,5 min de voz, votações | 0,7–1 h | 1–1,5 h |
| Lutas: 12 encontros no caminho principal, alguns evitáveis; 15 no total; 8 a 12 min cada | 1–2 h | 2–3 h |
| Exploração e deslocamento: cerca de 18 mapas no caminho principal, 28 no total | 1–1,5 h | 1,5–2,5 h |
| Testes, alavancas, objetos, menus, descanso, loja | 0,3–0,5 h | 0,5–1 h |
| **Total** | **3–5 h** | **5–8 h** |

**Fica muito abaixo da meta.** Mesmo na leitura mais generosa, a campanha completa chega a um
terço do mínimo de 15 horas.

Pontos que encurtam o jogo:

- **Mapas vazios.** `m19` a `m28` têm 2 ou 3 entidades.
- **Missões curtas.** A maioria tem 1 a 3 objetivos.
- **Diálogos que acabam em 2 nós.**
- **Laterais sem recompensa.** Dão 25 a 140 de experiência, contra 300 a 3.800 das principais, então
  quase nada motiva a fazê-las.

Pontos que alongariam o jogo de forma artificial e **não** devem ser a solução: lutas repetidas,
caminhadas longas, idas e voltas.

## 5. Visual

### Mapas

Os 28 mapas foram renderizados inteiros e comparados com os de *O Sumiço de Téo*.

- **Dois tamanhos.** Todos os mapas externos e cavernas têm 39×29 células, e todos os interiores, 31×25.
- **Modelo repetido.**
  - Os externos são retângulos emoldurados por árvores, quase sempre cortados por uma estrada
    horizontal no meio.
  - As cavernas são retângulos com a mesma borda inferior irregular.
  - A semelhança média entre interiores é 0,85, e dois deles (`m07` e `m17`) estão em 0,97.
- **Interiores vazios.** São pisos de madeira com um tapete e duas tochas, sem móveis, balcões,
  lareiras ou objetos de cena. A taverna e a ferraria de *O Sumiço de Téo* são o contrário disso.
- **Vilas sem vila.** Os povoados têm duas ou três cabanas soltas. A vila de *O Sumiço de Téo* tem
  castelo, casas, rio, ponte, pasto, espantalho e placas.
- **Pouca razão para explorar.** Há 5 baús em 28 mapas, e os cantos dos mapas não guardam nada.
- **O que funciona:**
  - a iluminação das cavernas: tochas e cristais;
  - a legibilidade;
  - as colisões, que não mostraram problema nas rotas simuladas;
  - o mapa da região, com névoa sobre o que ainda não foi descoberto.

Comparados às sprints anteriores, os mapas são o maior retrocesso visual do projeto.

### Interface (720p e 1080p)

| Tela | Avaliação |
|---|---|
| Menu e abertura | Ilustração bonita; legenda legível nas duas resoluções |
| Primeiro mapa | Rastreador de missão, título do lugar, aviso de nova missão e cartão de dica cabem sem sobreposição |
| Mapa da região | Claro, com névoa, legenda à direita e relógio do dia |
| Pausa e dicas | Legíveis; cada jogador escolhe o próprio nível de dicas |
| Diário | As abas cobrem parte da faixa com o nome do lugar (polimento) |
| Início da luta | **Problema.** A câmera deixa heróis e inimigos encostados nas bordas da tela. Em 720p, os rótulos de iniciativa ficam cortados. O cartão de dica cobre o lado dos inimigos. Numa TV com corte de bordas (*overscan*), combatentes podem ficar fora da imagem |

## 6. Combate e balanceamento

### Simulações independentes

Montei uma matriz com quatro partes:

- cada uma das **10 duplas** contra os **15 encontros**, no nível em que a área costuma ser alcançada;
- 3 sementes para cada combinação;
- 50 lutas extras em `e12`;
- grupos de 1 e de 4 heróis, para comparação.

Os dados são reais, sem resultado forçado, e a IA do jogo controla os heróis. Ao todo foram
**640 lutas**.

| Encontro | Nível | Vitórias da dupla | Rodadas (média) | Heróis caídos (média) |
|---|---|---|---|---|
| `e01` | 1 | 100% | 2,6 | 0,1 |
| `e06` | 1 | **70%** | 4,0 | 0,6 |
| `e07` | 1 | 83% | 2,8 | 0,4 |
| `e08` | 1 | 86% | 2,7 | 0,3 |
| `e15` | 1 | 96% | 2,0 | 0,1 |
| `e09` | 2 | 100% | 2,6 | 0,0 |
| `e12` (opcional) | 2 | **48%** (38 de 80) | 5,6 | 1,3 |
| `e12` (opcional) | 3 | 78% | 4,6 | 0,6 |
| `e10` | 3 | 96% | 3,0 | 0,1 |
| `e11` | 3 | 100% | 2,5 | 0,0 |
| `e04` | 4 | 100% | 2,0 | 0,0 |
| `e13` | 4 | 93% | 3,1 | 0,2 |
| `e14` | 4 | 100% | 1,8 | 0,0 |
| `e16` | 4 | 100% | 2,2 | 0,0 |
| `e17` | 4 | 96% | 2,1 | 0,1 |
| `e05` (decisivo) | 5 | **100%** | **1,7** | **0,0** |

Resultados com um herói sozinho: guerreiro 27 de 30 vitórias, clérigo 23 de 30. Com quatro heróis:
29 de 30.

### Leitura dos resultados

- **Curva invertida.**
  - A luta mais perigosa do jogo é `e12`, que é opcional, aparece no capítulo 2 e é liberada por
    uma missão lateral.
  - Em `e12` no nível 2, mago com mago perdeu as 8 lutas, e mago com ladino venceu 1 de 8.
  - Do capítulo 3 em diante, quase tudo termina em duas ou três rodadas, sem baixas.
- **O encontro decisivo não ameaça.**
  - Para duas pessoas, `e05` coloca em campo um grupo pequeno de inimigos de nível baixo, que
    também desistem cedo (`flee_at`).
  - Tem menos risco que encontros comuns do capítulo 1.
  - Não deve haver clímax de campanha decidido em menos de duas rodadas.
- **Pico no começo para conjuradores.** Em `e06`, nível 1, a dupla mago e clérigo perdeu as 3
  lutas, e clérigo com clérigo venceu 1 de 3.
- **Ressalvas.** A simulação é otimista e pessimista ao mesmo tempo:
  - Cada luta começa com vida e magias cheias, o que favorece os heróis.
  - Os heróis lutam com o equipamento inicial, sem as recompensas da campanha, o que os prejudica.
  - A IA não joga como uma pessoa, para melhor ou para pior.
- **Mesmo assim, a tendência é clara.** As lutas dos capítulos 3 a 5 estão fáceis demais para duas
  pessoas.

### Outros pontos

- **Variedade.** Há bastante criatura comum, mas faltam objetivos diferentes de "derrotar todos":
  proteger, escapar, segurar uma posição, negociar no meio da luta.
- **Alternativas ao combate.** Existem: diálogo evita `e01` e `e04`, e há retirada e rendição.
- **Derrota.** O grupo escolhe tentar de novo ou voltar para antes da luta. Não há consequência
  narrativa; só `e05` tem um texto próprio de derrota. Para jogar no sofá é aceitável, mas a escolha
  está pouco aproveitada.
- **Recursos.** São 6 itens, 1 loja, 1 estalagem e 2 acampamentos. As recompensas são quase todas
  ouro e poções; só duas missões dão item mágico.
- **Experiência.** As missões laterais quase não contam. O ritmo de nível depende só das principais.

## 7. Tutorial contextual

O pacote tem **33 dicas**, das quais **8 com voz**.

- **Aparecem na hora certa.** Desde a correção do Codex, o cartão só aparece com o jogo livre, sem
  janela aberta. Explica o que acabou de acontecer, e não por cima da janela.
- **Ajuda por jogador.** Cada jogador escolhe quantas dicas quer ver (Iniciante e outros níveis).
  A escolha fica gravada.
- **Releitura.** Todas as dicas ficam no diário, na aba Guia. Não é preciso manual.
- **Falhas:**
  - não há dica para a votação em grupo;
  - no início da luta, o cartão cobre o lado dos inimigos;
  - a dica de luta aparece já com a luta aberta. Seria melhor uma linha curta antes do primeiro
    turno, ou o cartão em outro canto.

## 8. Som

**Verificado automaticamente:**

- **Voz e ferramenta preservadas.** `tools/voice/narrator.json` e as 53 faixas de *O Sumiço de Téo*
  não mudaram desde `v0.9.0`.
- **Faixas prontas.** `narrator.py status` e `check` dão como prontas as 53 falas, as 40 novas e as 8 dicas.
- **Testes da ferramenta.** Os 19 testes Python passam.
- **Formato e nível.** As 40 faixas novas estão em mono, a 20.727 Hz, com RMS entre −22 e −20 dBFS e pico
  de no máximo −1 dBFS. É o mesmo padrão das 53 anteriores.
- **Música.** Cinco temas já existentes são reaproveitados (mistério, castelo, caverna, triunfo e
  chefe), com coerência por lugar.

**Pendente de escuta humana:** pronúncia, ritmo, eco, sincronia percebida das legendas, abaixamento da
música sob a voz e transições. Nenhuma fala foi aprovada de ouvido nesta auditoria.

**Observação:** as faixas novas usam só três estilos de voz (calmo, mistério e suspense), contra
sete em *O Sumiço de Téo*. Mais variedade combinaria com momentos de ação e de alívio.

## 9. Técnica

- **Arquitetura.**
  - A campanha é um pacote declarativo e o motor ganhou pouco, sempre de forma genérica:
    votação em grupo, efeito de dano de ambiente, exportação de herói, livro de vozes das dicas e
    marca do jogo.
  - A pasta de usuário foi mantida com `custom_user_dir`, então personagens e salvamentos antigos
    continuam no mesmo lugar.
- **Código.**
  - Tem padrão, tipagem e testes consistentes.
  - `Vitality.take` mudou o valor de retorno, mas é equivalente para quem já usava.
  - O herói exportado ao final vira uma ficha nova e não sobrescreve a original.
- **Salvamentos.**
  - Gravei no meio da campanha com duas pessoas, fechei e retomei pelo disco. Mapa, marcas, decisão,
    missões, campanha, heróis e pontos de vida voltaram idênticos.
  - Com uma janela aberta, a gravação é recusada com aviso.
- **Travamentos.** Nenhuma marca é exigida sem que algo a defina. O percurso do Codex chega ao fim
  por três rotas diferentes.
- ***O Sumiço de Téo*.** A suíte completa, que inclui a demonstração, passa, e os 7 mapas dela
  continuam idênticos.
- **Desempenho.** 117 a 120 FPS em janela, em 720p e 1080p.
- **Avisos de "recursos em uso" ao fechar.**
  - Já existiam em `v0.9.0`: 233 objetos e 156 textos ao fim da suíte. Agora são 250 e 170.
  - Vêm da infraestrutura de testes. O jogo de verdade, em janela (menu → mundo → luta → menu, duas
    vezes), deixou só 2 objetos, e a tela inicial não deixou nenhum.
  - Não é regressão do Codex, mas convém arrumar a limpeza dos testes.
- **Testes fracos.**
  - A matriz de combate aceita qualquer resultado com mais vitórias que grupos.
  - A ficha de teste com classe deixa pontos de atributo sem gastar. O formato de salvamento recusa
    essas fichas, então os testes não conseguem verificar a gravação de heróis com classe.
- **Licenças.** O pacote não trouxe recursos gráficos ou sonoros novos de terceiros: as ilustrações
  e as vozes são geradas no próprio projeto, e os créditos foram preservados.

### Ocorrências fora do código

- **Salvamento do Téo alterado.** O salvamento `1796755465-2ae2df6a`, de *O Sumiço de Téo* com um
  jogador, foi modificado às 17:21 de 9 de dezembro por uma execução em janela. Um salvamento novo foi
  criado às 17:22. Não foram minhas execuções, e não dá para saber se foi a validação do Codex ou uma
  sessão sua. Nada foi apagado. Os 5 personagens e as configurações estão intactos.
- **Log daquela execução.** O executor de testes grava um log no perfil real, e o Godot guarda só os 5
  mais recentes. As minhas execuções sem janela acabaram descartando o log daquela execução. O
  conteúdo dele já tinha sido registrado antes.
- **Disco.** Restam cerca de 300 MB livres. A maior parte do espaço está em cerca de 7 GB de arquivos
  temporários de sprints anteriores (vídeos e áudios de trabalho), na pasta temporária do Claude Code.
  Não fazem parte desta auditoria e não foram apagados. Convém autorizar essa limpeza à parte.

## 10. Notas

| Área | Nota | Justificativa |
|---|---|---|
| História | 5 | Premissa original e coerente, mas narrada de forma obscura; a motivação demora a aparecer |
| Personagens | 3 | 26 nomes com pouca personalidade, sem história pessoal nem reação ao passado |
| Diálogos | 4 | Frases bem escritas, mas curtas, funcionais e com poucas opções |
| Exploração | 3 | Pouco a descobrir: 5 baús, nenhum segredo, cantos vazios |
| Qualidade dos mapas | 3 | Legíveis e sem erros de colisão, mas feitos por modelo, repetitivos e com interiores vazios |
| Missões | 4 | Estrutura correta e decisões reais, mas missões curtas e laterais sem peso |
| Combate | 6 | O sistema herdado é bom, e há alternativas por diálogo; faltam objetivos variados |
| Balanceamento | 3 | Curva invertida: pico opcional no capítulo 2 e encontro decisivo trivial |
| Multiplayer | 7 | Duas pessoas funcionam bem: votação, confirmação conjunta, dicas por jogador, gravação e retomada |
| Tutorial contextual | 7 | Dicas no momento certo e relidas no Guia; falta a votação, e o cartão atrapalha a luta |
| Imersão | 4 | Ilustrações e música ajudam, mas os mapas vazios e os diálogos curtos quebram o clima |
| Narração | 6 | Faixas consistentes com o padrão aprovado; poucos estilos; escuta humana pendente |
| Trilha sonora | 6 | Reaproveitamento coerente; nenhum tema novo; escuta pendente |
| Arquitetura | 8 | Campanha como pacote; o motor cresceu pouco e de forma genérica |
| Qualidade do código | 8 | Limpo e testado; a matriz de combate e as fichas de teste precisam de reforço |
| Desempenho | 8 | 117 a 120 FPS a 1080p; memória estável; sem vazamento relevante no jogo |
| Estabilidade | 8 | 856 testes, 640 lutas, retomada pelo disco: sem travamento |
| Duração da campanha | 2 | 3 a 8 horas estimadas, contra a meta de 15 a 25 |
| Potencial de diversão | 5 | A base cooperativa diverte, mas o conteúdo acaba cedo e as lutas finais não desafiam |
| **Geral** | **5,3** | Média simples das 19 áreas |

## 11. Problemas por gravidade

### Críticos

1. **Duração e profundidade muito abaixo da meta.** São 3 a 5 horas pelo caminho direto e 5 a 8
   completa, contra 15 a 25. O objetivo da sprint ("primeira grande campanha") não foi alcançado.

### Importantes

2. **Mapas por modelo,** repetitivos e com interiores vazios. É um retrocesso visual em relação a
   *O Sumiço de Téo*.
3. **Diálogos e personagens rasos:** cerca de 80 palavras por NPC e 54 opções em toda a campanha.
4. **Curva de dificuldade invertida.** O encontro decisivo `e05` é trivial para duas pessoas, e o
   opcional `e12`, no nível 2, derrota metade das duplas.
5. **Pico no início para duplas de conjuradores** (`e06`).
6. **Missões laterais sem peso.** Dão pouca experiência, recompensas fracas e têm 1 ou 2 objetivos.
7. **Decisões e marcas sem efeito:** `d03`, a opção `b` de `d06` e oito marcas nunca lidas.
8. **Enquadramento do início da luta.** Combatentes nas bordas, rótulos cortados em 720p e o cartão
   de dica sobre os inimigos.
9. **O dragão pesa pouco** frente à proposta (ver anexo).

### Melhorias desejáveis

10. Narração menos elíptica nos momentos que explicam o objetivo.
11. Tensão dramática desde o capítulo 1.
12. Objetivos de luta variados e consequências narrativas de derrota em algumas lutas.
13. Dica para a votação em grupo.
14. Mais estilos de voz nas falas novas, quando houver falas novas.
15. Matriz de combate com limites por encontro, para pegar desequilíbrio automaticamente.
16. Fichas de teste com pontos totalmente distribuídos.
17. Limpeza dos recursos ao fim da suíte de testes.

### Polimento

18. As abas do diário cobrem a faixa com o nome do lugar.
19. Dois interiores praticamente idênticos (`m07` e `m17`).
20. O título "Rodada 1" aparece duas vezes na tela da luta.

## 12. Pronto para uma primeira sessão real com duas pessoas?

**Sim, como sessão de teste**, com expectativas ajustadas:

- Tecnicamente, o jogo está estável. Grava, retoma e funciona com dois controles.
- O tutorial dispensa manual.
- A sessão vale para observar o tempo real gasto em cada capítulo e as dúvidas de quem joga.
- Recomendo jogar os capítulos 1 e 2 e anotar o tempo, não a campanha inteira.

**Não**, como a campanha de 15 a 25 horas: falta conteúdo, e o fim não desafia.

## 13. Proposta para a Sprint 12

**Objetivo:** expandir A Mina Perdida até uma aventura de 15 a 25 horas com conteúdo significativo, sem
repetição artificial, preservando a história central, os nomes, a região e o tom criados na Sprint 11.

### Princípios

- **Nada de enchimento.** Cada hora a mais vem de uma das quatro fontes: conversa com escolha,
  exploração com descoberta, enigma ou luta com propósito. Nada de lutas repetidas, caminhadas longas
  ou idas e voltas forçadas.
- **A história central não muda.** Os acontecimentos, as decisões e o final continuam os mesmos. A
  expansão aprofunda o caminho até eles.
- **Medição em vez de suposição.** Tempo de jogo por capítulo registrado nas sessões humanas. Nenhuma
  duração será declarada sem medir.

### Metas de conteúdo

As metas são aproximadas e devem ser validadas com uma sessão humana a cada etapa.

| Área | Hoje | Meta | Como |
|---|---|---|---|
| Diálogos | ~2.700 palavras, 54 opções | 25.000–30.000 palavras, 400 ou mais opções | Três camadas por NPC importante: apresentação, história pessoal e reação às decisões. Conversas que mudam com o que o grupo fez |
| Personagens | 26 rasos | 26 aprofundados e 15 a 20 novos | 3 ou 4 personagens recorrentes com arco próprio; tensão dramática em todos os capítulos; representação visual correta de personagens especiais (com licença verificada) |
| Missões | 25, com 1 a 3 objetivos | 45 a 50, laterais com 3 a 6 objetivos | Laterais ligadas às decisões principais, com mais de um desfecho; uso das marcas que hoje ficam paradas |
| Exploração | 5 baús, sem segredos | 20 a 30 tesouros e de 15 a 20 segredos | Áreas opcionais, passagens escondidas, livros e marcas que contam a história do lugar |
| Enigmas | Alavancas isoladas | 10 a 12 enigmas | Enigmas de vários passos e para duas pessoas, como alavancas simultâneas ou um jogador guiando o outro. As soluções ficam só em `docs/SPOILERS/` |
| Encontros | 15 | 30 a 35 | Inimigos e objetivos variados (proteger, escapar, segurar, emboscada, negociação); alternativas sem luta; desfechos de derrota com consequência em algumas lutas |
| Consequências | Decisões com efeito só no epílogo | Cada decisão com pelo menos duas consequências visíveis antes do final | Mudanças em diálogos, mapas, encontros e na reputação junto às vilas; efeito para `d03` e para a opção `b` de `d06` |
| Mapas | 28 por modelo | 28 refeitos e 8 a 12 novos | Desenho à mão no estilo aprovado (Tiny Swords e LPC, base `demos/village_look`); interiores mobiliados; silhueta própria por lugar; tamanhos variados |

### Balanceamento

- Refazer a curva: o encontro decisivo `e05` precisa ser **difícil ou mortal** para duas pessoas no
  nível 5, e o `e12` deve chegar mais tarde ou ser aliviado.
- Suavizar o `e06` para duplas de conjuradores.
- Dar peso às missões laterais na experiência e nas recompensas: itens únicos, aliados, atalhos,
  informação.
- Avaliar se o nível máximo 5 basta para 15 a 25 horas. Subir para 6 ou 7 seria uma mudança de regras,
  a decidir com você antes.
- Transformar a matriz de 640 lutas desta auditoria em teste permanente, com limites de vitória e de
  rodadas por encontro e por dupla.

### Interface, tutorial e som

- **Luta.** Enquadrar o início para que todos os combatentes caibam na área segura da tela. O cartão
  de dica não pode cobrir o campo de luta.
- **Tutorial.** Criar a dica da votação em grupo e revisar as dicas que coincidem com a abertura de
  uma luta.
- **Diário.** Corrigir a sobreposição das abas com a faixa do lugar.
- **Voz.**
  - Falas novas só para conteúdo novo, com a mesma voz aprovada e sem tocar nas 53 faixas existentes
    nem em `narrator.json`.
  - Mais estilos de voz.
  - Cada lote fica pendente de escuta sua.
- **Música.** Avaliar 2 ou 3 temas novos com licença verificada: vila, viagem, tensão.

### Técnica

- Fichas de teste válidas para salvamento.
- Limpeza dos recursos no fim da suíte.
- Validação automática de mapas: entidades mínimas por área e semelhança máxima entre mapas.
- Todas as verificações sem spoilers nos documentos públicos.

### Etapas sugeridas

A sprint fica grande, então proponho dividir em etapas com ponto de controle:

1. **12A, base.**
   - Ferramentas de mapa feito à mão e validação visual.
   - Matriz de balanceamento permanente.
   - Correções de interface (luta, diário, dica da votação).
   - Refazer os mapas e o conteúdo do capítulo 1 como modelo de qualidade.
   - **Ponto de controle:** você joga o capítulo 1 com outra pessoa, e medimos o tempo real.
2. **12B, capítulos 2 e 3.** Mapas, personagens, missões, enigmas e encontros, com a mesma régua.
   Nova sessão humana.
3. **12C, capítulos 4 e 5.** Mapas, personagens, missões e o encontro decisivo reequilibrado, com
   consequências visíveis.
4. **12D, acabamento.** Falas novas para sua escuta, revisão completa de spoilers, duração medida e
   versão local.

Cada etapa só começa com a sua aprovação da anterior.
