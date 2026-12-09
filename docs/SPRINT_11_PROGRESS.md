# Sprint 11: Legends Unwritten, a primeira grande campanha

Registro de cada etapa, escrito durante o trabalho. Nada aqui revela a história das campanhas: o que precisa de
spoiler fica em [SPOILERS/](SPOILERS/README.md), que quem vai jogar não deve abrir.

| Etapa | Situação |
| --- | --- |
| 11.0 Preparação e reconhecimento | Pronta |
| 11.1 A aventura do PDF: procedência e permissões | Pronta. **Impedimento registrado** |
| 11.2 Mapas declarados pela campanha | Planejada |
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
