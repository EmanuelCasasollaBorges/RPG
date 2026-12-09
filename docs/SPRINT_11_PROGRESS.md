# Sprint 11: Legends Unwritten, a primeira grande campanha

Registro de cada etapa, escrito durante o trabalho. Nada aqui revela a história das campanhas: o que precisa de
spoiler fica em [SPOILERS/](SPOILERS/README.md), que quem vai jogar não deve abrir.

| Etapa | Situação |
| --- | --- |
| 11.0 Preparação e reconhecimento | Pronta |
| 11.1 A aventura do PDF: procedência e permissões | Pronta. **Impedimento registrado** |
| 11.2 Mapas declarados pela campanha | Pronta |
| 11.3 Criaturas, conjuração inimiga e rendição | Planejada |
| 11.4 Mapa regional e viagens | Planejada |
| 11.5 Tutorial contextual e assistência por jogador | Planejada |
| 11.6 Armadilhas, dano da história e decisões do grupo | Planejada |
| 11.7 Nome do jogo e heróis para outras campanhas | Planejada |
| 11.8 A campanha original, capítulo por capítulo | Planejada |
| 11.9 Voz e cenas da campanha | Planejada |
| 11.10 Balanceamento e simulações | Planejada |
| 11.11 Documentação de campanhas | Planejada |
| 11.12 Validação | Planejada |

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
7. **A campanha original (11.8).** Escrita e testada capítulo por capítulo, cada um com commit próprio.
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

