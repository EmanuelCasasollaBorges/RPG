# Sprint 11: Legends Unwritten, a primeira grande campanha

Registro de cada etapa, escrito durante o trabalho. Nada aqui revela a história das campanhas: o que precisa de
spoiler fica em [SPOILERS/](SPOILERS/README.md), que quem vai jogar não deve abrir.

| Etapa | Situação |
| --- | --- |
| 11.0 Preparação e reconhecimento | Pronta |
| 11.1 A aventura do PDF: procedência e permissões | Pronta. **Impedimento registrado** |
| 11.2 Mapas declarados pela campanha | Pronta |
| 11.3 Criaturas, conjuração inimiga e rendição | Pronta |
| 11.4 Mapa regional e viagens | Pronta |
| 11.5 Tutorial contextual e assistência por jogador | Cartão, diário, pausa, persistência e oito gravações verificados em testes |
| 11.6 Armadilhas, dano da história e decisões do grupo | Votação e dano de exploração implementados. Armadilhas compostas por dados |
| 11.7 Nome do jogo e heróis para outras campanhas | Título, slogan e cópia de continuidade implementados |
| 11.8 Legends Unwritten — A Mina Perdida | Cinco capítulos jogáveis, campanha original autorizada |
| 11.9 Voz e cenas da campanha | 40 faixas em português e três ilustrações inéditas |
| 11.10 Balanceamento e simulações da campanha | Percursos, arenas e salvamento testados |
| 11.11 Documentação de campanhas | Arquitetura e guia escritos |
| 11.12 Validação | 856 testes passaram. Versão local `v0.10.0`. Avaliação física e duração em sessão humana pendentes |

## 11.0 Preparação e reconhecimento

- Ponto de partida: tag `v0.9.0`, árvore limpa, ramo `main`.
- Cinco arquivos de personagens, uma aventura salva (com a cópia anterior) e as configurações estão no computador. A soma
  de cada um foi anotada, fora do projeto, para conferir no fim. Nenhum foi aberto.
- Lido: arquitetura, formato das campanhas, regras, combate, inventário, magias, descansos, salvamento, áudio, narração e
  os registros das sprints 3 a 10.
- O motor já faz por dados quase tudo o que a sprint pede: diálogos com testes, missões, encontros com saída sem luta,
  lojas, hospedagens, acampamentos, noites, cenas narradas, voz, encerramento e crônica dos heróis. Os níveis 1 a 5 e as
  magias até o 3º círculo existem.
- O que falta, e entra nesta sprint:
  - **Mapas:** os sete cenários são cenas do Godot, feitas por um gerador que não ficou no repositório. Uma campanha só
    escolhe entre eles. Uma campanha independente precisa trazer os próprios mapas.
  - **Criaturas:** só seis, cada uma com uma folha de quadros própria.
  - **Inimigos que conjuram**, rendição, armadilhas, dano narrativo, mapa regional e tutorial contextual: não existem.

## 11.1 A aventura do PDF: procedência e permissões

O arquivo pedido está em Downloads com o nome da aventura. Dele, só foram lidos os metadados, sem abrir o conteúdo:
64 páginas, criado em 6 de agosto de 2014. Combina com o livro do Starter Set de 2014, e não com a edição de 2023. O
arquivo não foi alterado, copiado nem movido, e nada dele está no repositório.

**Conferência das permissões:**

| Fonte | O que permite | Cobre a adaptação? |
| --- | --- | --- |
| SRD 5.1, em CC BY 4.0 | Regras, raças e classes básicas, magias e parte das criaturas | Não. Aventuras publicadas, lugares, personagens e enredos não fazem parte do SRD |
| Política de conteúdo de fãs da Wizards of the Coast | Conteúdo de fã gratuito, compartilhado com a comunidade, marcado como não oficial | Não claramente. Os trechos consultados proíbem usar mecânicas fora do SRD sem permissão escrita e pedem aprovação prévia para o que a política não cobre. Nenhum trecho autoriza reproduzir ou adaptar uma aventura inteira |
| Posse do PDF | Ler | Não. O próprio pedido da sprint diz isso |

A página oficial da política não abriu: o certificado do site falhou no programa de busca e na linha de comando, e o
arquivo da Wayback Machine recusou o acesso. A conferência usou os trechos que os mecanismos de busca mostram da página
oficial e de cópias dela. Por isso ela é suficiente para dizer que **não há autorização**, mas não para afirmar o
contrário.

**Decisão.** Como o pedido manda para esse caso, nenhum conteúdo protegido da aventura entra no jogo: nem texto, nem
nomes, nem lugares, nem estrutura. O PDF não será lido além dos metadados. A sprint segue com:

1. todos os sistemas genéricos que a campanha precisaria, que servem a qualquer aventura;
2. uma **campanha original**, escrita para o jogo, do nível 1 ao 5, com começo, meio e fim, usando só criaturas e regras
   do SRD 5.1.

A campanha original não imita a estrutura da aventura do PDF, para não estragar a surpresa de quem pretende jogá-la um dia.
Se a autorização vier, a aventura do PDF pode virar outro pacote, no mesmo formato, sem mudar o motor.

**Para liberar o impedimento** seria preciso uma licença ou permissão escrita da Wizards of the Coast para a adaptação
digital. A autorização do dono do projeto não basta, porque o direito não é dele.

### Atualização de escopo

O jogador autorizou expressamente a criação de **Legends Unwritten — A Mina Perdida** como
campanha inédita. A decisão anterior sobre os direitos de Lost Mine of Phandelver fica como
registro de procedência. O PDF fica em Downloads, separado do repositório.

O art. 29, III a V, da Lei 9.610/1998 prevê autorização prévia e expressa para adaptação,
tradução e inclusão em fonograma ou produção audiovisual. O art. 46, II, trata da reprodução
privada de pequenos trechos. A licença CC BY 4.0 aplica-se ao SRD 5.1. O item 4 da política
de fãs da Wizards exclui o uso da propriedade intelectual da empresa em outros jogos,
inclusive gratuitos. A resposta sobre grupos privados na mesma política trata de jogar
campanhas online com login.
Uma permissão do titular precisaria cobrir adaptação digital integral e tradução/narração
em português, incluindo qualquer texto, mapa ou ilustração oficial que fosse reproduzido.
[Lei 9.610/1998](https://planalto.gov.br/ccivil_03/leis/l9610.htm) ·
[SRD 5.1](https://media.wizards.com/2023/downloads/dnd/SRD_CC_v5.1.pdf#page=1) ·
[Política de fãs da Wizards](https://company.wizards.com/pt-BR/legal/fancontentpolicy)

## Plano

As etapas seguem a ordem em que dependem uma da outra. Cada uma termina com testes e um commit.

1. **Mapas declarados pela campanha (11.2).** Um mapa pode vir da própria pasta da campanha, como texto: uma grade de
   letras para o chão, a água, os penhascos, as paredes e as árvores, mais a lista de objetos do cenário, entradas, pontos,
   luz e sons. Um construtor monta no jogo o mesmo tipo de mapa que as cenas de hoje, com colisões, sombras, água animada e
   a grade das lutas. Os objetos são escolhidos pelo nome, de um catálogo do jogo: a campanha continua sem código.
2. **Criaturas (11.3).** Variações de cor, tamanho e transparência sobre as folhas que já existem, para ter mais criaturas
   sem arte nova de origem incerta. Criaturas do SRD 5.1 que a campanha usa, inimigos que conjuram magias do catálogo,
   rendição e retirada escritas no encontro.
3. **Mapa regional (11.4).** Um mapa da região, desenhado pelo jogo a partir dos dados da campanha, com os lugares que o
   grupo já conhece, onde ele está, as missões de cada lugar e o tempo de viagem. Viajar passa o tempo e pode trazer um
   acontecimento escrito pela campanha.
4. **Tutorial contextual (11.5).** Explicações curtas, na primeira vez que cada mecânica aparece, para cada jogador
   conforme o nível de assistência que ele escolheu. Não param o jogo de ninguém, ficam guardadas no diário e não se
   repetem. A conta de cada rolagem fica visível, sem mostrar o que só o mestre sabe.
5. **Armadilhas e decisões (11.6).** Armadilhas escondidas, que se acham, desarmam ou disparam; dano escrito pela
   história; decisões tomadas pelo grupo inteiro, por voto.
6. **Nome e continuidade (11.7).** Legends Unwritten na tela inicial e na janela, sem mudar a pasta onde ficam os heróis
   e as aventuras salvas. No fim de uma campanha, o grupo pode guardar os heróis para outra.
7. **A Mina Perdida (11.8).** Pacote original completo, com desafios e ramificações próprios.
8. **Voz e cenas (11.9)** com a receita aprovada na Sprint 10, sem mexer nela nem nas 53 falas já gravadas.
9. **Balanceamento (11.10):** todas as duplas de classes, inclusive repetidas, e grupos de 1 a 4, com dados de verdade.
10. **Documentação (11.11):** `CAMPAIGN_ARCHITECTURE.md` e `CAMPAIGN_CREATION_GUIDE.md`.
11. **Validação (11.12):** testes, janela de verdade em 720p e 1080p, cópia limpa do repositório e os dados do computador
    conferidos pela soma.

## 11.2 Mapas declarados pela campanha

- Um mapa da campanha pode apontar, em `layout`, para um arquivo da pasta dela, no lugar de `scene`. O arquivo tem uma grade
  de letras, uma por casa, e três estilos: ao ar livre (casas de 64 pixels, com hora, nuvens e névoa), caverna (paredes de
  pedra, escura) e interior (casas de 32 pixels, paredes de reboco ou de pedra, piso de madeira, pedra ou terra).
- As letras dizem grama, trilha, areia, água, ponte, penhasco, rocha, vazio, árvore, árvore seca, pedra e cerca, conforme o
  estilo. Uma legenda própria do mapa troca o que cada letra quer dizer.
- Objetos do cenário vêm de um catálogo do jogo, pelo nome: as cenas de `src/world/props`. A campanha continua sem código.
  Entraram 16 peças novas: três casas, quatro tendas, tronco, estaca, pedra pequena, arbusto, ossos, abóbora e torre em ruínas.
- O `MapBuilder` monta um `GameMap` igual aos cenários: chão com bordas, trilhas, espuma na margem, ponte com sombra,
  penhascos com grama em cima e sombra embaixo, paredes de caverna e de casa, colisão, uma volta fechada em torno do mapa,
  objetos ordenados pela altura, tapetes e tochas embaixo de quem passa, mato espalhado com semente fixa, luz e sons.
- Tudo é conferido ao abrir a campanha: linhas do mesmo tamanho, letras conhecidas, objetos que existem, pontos dentro do
  mapa e cada um dos quatro lugares de cada entrada em chão livre. A luta, os passos, a luz e a câmera não precisaram mudar.
- `demos/map_preview` fotografa os mapas de uma campanha, com entradas e pontos marcados, para conferir sem jogar.
- O executor de testes ganhou `-- --only=nome`, para rodar só algumas suítes.
- 6 testes novos. Os 33 de mapas e campanhas passam.

## 11.3 Criaturas

- 11 criaturas novas do SRD 5.1, com os números do livro: hobgoblin, bugbear, worg, lobo atroz, zumbi,
  cultista, acólito, fanático, capanga, batedor e ogro. O catálogo passou de 6 para 17.
- Sem arte nova: uma folha serve a várias criaturas, com cor (`tint`) e tamanho (`scale`) próprios. O ogro, o
  worg e o lobo atroz são grandes e ocupam quatro casas, o que o combate já sabia fazer.
- Inimigos conjuram: `CreatureMagic` usa a dificuldade, o bônus e os espaços do bloco de estatísticas, e o
  mesmo `MagicBrain` dos heróis escolhe a magia. Acólito e fanático usam só as magias que o jogo já tem.
- Dois traços novos, Vantagem Marcial e Fortitude Morta-Viva.
- Rendição: um humanoide encurralado e sem coragem larga as armas, o que conta como vitória e fica na história
  (`"is": "surrendered"`), também depois de gravar. Retratos antigos continuam abrindo.
- `demos/creature_gallery` fotografa o catálogo inteiro.
- Ficaram de fora o carniçal e o capitão bandido, cujos poderes pediriam regras que o combate ainda não tem.
  Assim, nenhuma regra muda sem aviso.
- 10 testes novos e 2 testes antigos de criaturas generalizados (a besta usa a Destreza). 831 testes, todos
  passando.

## 11.4 Mapa da região e viagens

- Duas coleções novas da campanha, `places` e `roads`, e `region` em `campaign.json`, com o nome e os
  desenhos (matas, rios, lagos, brejos, campos, montanhas e colinas).
- Revelação aos poucos: um lugar sem `known_if` só aparece depois de visitado, e uma estrada, quando os dois
  lados forem conhecidos e as condições dela forem verdade. O resto fica sob névoa.
- A janela, com M ou Create (Share no DualShock 4), mostra onde o grupo está, os lugares, as estradas e as
  marcas das missões (`place` em um objetivo). Ao lado, a descrição, a situação, o tempo de viagem, as
  estradas, por onde passa e a hora de chegada. Direções escolhem; confirmar duas vezes parte.
- A viagem segue o caminho mais curto, passa as horas no relógio e pode ter um acontecimento por viagem,
  cada um uma vez só, com o dado gravado. Um efeito `travel` interrompe a viagem, para emboscadas.
- Só se viaja do mapa aberto do lugar: de dentro de uma casa ou de uma mina, é preciso sair antes.
- Os lugares visitados, os acontecimentos e as vezes em que cada estrada foi percorrida ficam no retrato.
  Retratos antigos abrem conhecendo o lugar onde o grupo está.
- A análise de alcance da campanha considera as viagens e os acontecimentos das estradas.
- `demos/region_preview` fotografa o mapa da região de uma campanha.
- A decisão de viajar é de quem abriu o mapa. A votação do grupo, para decisões importantes, fica para 11.6.
- 9 testes novos. 840 testes, todos passando.

## 11.5 Tutorial contextual

- 33 dicas em português, três níveis de assistência por vaga e Guia no diário.
- A quinta aba fazia a faixa ultrapassar a área segura do diário em testes de paginação. As abas
  receberam uma margem horizontal menor no estilo da fita. Os 57 testes selecionados passaram em janela
  a 720p, com perfil de QA separado.
- Oito faixas importantes geradas com Piper e `pt_BR-cadu-medium`. O verificador de voz aprovou
  as oito faixas. Escuta humana continua pendente.
- A revisão das capturas mostrou que o cartão podia cobrir o Guia. A leitura agora é suspensa
  enquanto há uma janela da aventura ou pausa em primeiro plano, e o cartão reaparece ao fechar.
  Nove testes e captura automatizada passaram em cada resolução, 1280×720 e 1920×1080.

## 11.6 Votação e perigos da exploração

- Nós de diálogo com `group_vote` coletam um voto por vaga presente. A opção com mais votos
  prevalece e o empate abre nova rodada.
- Perigos podem combinar regiões, testes e condições existentes para detecção, desarme e disparo.
  O novo efeito de dano deixa ao menos 1 PV nos heróis de pé e grava o identificador aplicado.
- Foram verificados em janela empate, nova votação e persistência de dano após carregar.

## 11.7 Identidade e continuidade

- Título e slogan de Legends Unwritten na abertura. A configuração do projeto preserva o
  diretório de dados anterior de cada sistema.
- No resumo final, cada jogador pode usar Q ou L1 para guardar uma nova ficha com nível,
  experiência, talentos e magias aprendidas. Inventário, ferimentos e recursos gastos são da
  campanha concluída. A ficha original permanece disponível.

## 11.8–11.10 A Mina Perdida

- Pacote independente em `campaigns/original_mine`, com 5 capítulos, 28 mapas, 16 pontos de
  viagem regional, 26 NPCs, 25 missões, 15 encontros, 10 testes de perícia, 6 itens próprios,
  armadilhas, comércio e descanso. As missões principais garantem o avanço até o quinto
  nível em qualquer composição, inclusive pela rota sem combate obrigatório.
- As 40 falas em português usam Piper 1.9 e Cadu grave. Três ilustrações foram
  geradas para as cinematográficas. As faixas entram no pacote e o executável é independente
  do sintetizador. A biblioteca e as 53 faixas existentes permanecem disponíveis.
- Foram simulados 13 grupos até o encerramento, com avanço, impedimentos, falha de teste,
  alternativa a combate, retirada, carregamento, escolhas diferentes e verificação de
  recompensa única. A matriz de 39 combates nas arenas reais obteve 38 vitórias com dados
  sem resultados forçados, sementes fixas e a IA do jogo. Um teste entra pelo menu e
  grava uma partida com dois controles simulados.
- A duração de 15 a 25 horas é uma meta de ritmo. As simulações automáticas não medem o
  tempo de uma dupla jogando e explorando pela primeira vez.

## 11.11 Documentação

- [Arquitetura de campanhas](CAMPAIGN_ARCHITECTURE.md) cobre carregamento, validação e persistência.
- [Guia de criação](CAMPAIGN_CREATION_GUIDE.md) descreve mapas, progressão, decisões e recursos
  de um pacote local.

## 11.12 Verificação independente da campanha

- A matriz de simulações percorre as 10 duplas possíveis na demonstração, inclusive classes
  repetidas. A suíte existente cobre grupos de 1 a 4, partidas em várias sessões e troca de
  controles simulados.
- A demonstração tem 7 mapas, 9 NPCs, 6 missões, 5 encontros e 53 falas gravadas. As 53
  faixas passaram pela consulta de estado sem regeneração. Os 19 testes Python da ferramenta
  de voz passaram.
- O clone limpo, sem Piper nem modelos, foi importado e executou 852 testes com zero falhas
  e zero erros durante a suíte. O processo rodou com acesso à rede bloqueado. O Godot ainda
  registrou avisos e erros de limpeza de recursos ao encerrar a suíte.
- Após a correção visual do cartão, os 57 testes selecionados de tutorial, diário, diálogo
  e história passaram novamente no clone, com a rede bloqueada.
- Com A Mina Perdida instalada, foram executados 856 testes em um clone local importado
  sem Piper, com a rede bloqueada e um perfil de salvamento exclusivo. A suíte terminou com
  zero falhas e zero erros contados. Os avisos de limpeza ao encerrar ainda aparecem.
- Nas janelas de A Mina Perdida, a abertura, o primeiro mapa e o mapa regional abriram em
  1280×720 e 1920×1080. Uma amostra de 120 quadros com dois heróis registrou 120 FPS em
  ambas as resoluções, com 127 e 140 MiB de memória estática, respectivamente. Esse resultado
  mede a exploração inicial em janela. A leitura à distância, a escuta humana e a TV com
  controles PlayStation físicos continuam pendentes.

