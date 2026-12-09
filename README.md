# Legends Unwritten

**A Mina Perdida** é uma campanha original de cinco capítulos, disponível em **Nova campanha**
para grupos de um a quatro jogadores. A campanha e suas vozes acompanham o jogo e rodam localmente.

RPG 2D medieval cooperativo local, para até quatro jogadores na mesma tela,
inspirado em RPG de mesa. Feito em Godot 4 com GDScript.

A organização do código está em [docs/ARQUITETURA.md](docs/ARQUITETURA.md), e o formato
das campanhas, em [docs/CAMPANHAS.md](docs/CAMPANHAS.md). A identidade visual está em
[docs/ART_DIRECTION.md](docs/ART_DIRECTION.md); as regras do jogo, em
[docs/RPG_RULES.md](docs/RPG_RULES.md); o combate, em [docs/COMBAT_DESIGN.md](docs/COMBAT_DESIGN.md); os
itens, em [docs/INVENTORY_DESIGN.md](docs/INVENTORY_DESIGN.md); as magias, os talentos e os níveis, em
[docs/MAGIC_DESIGN.md](docs/MAGIC_DESIGN.md); os descansos e o tempo, em
[docs/REST_DESIGN.md](docs/REST_DESIGN.md); o salvamento, em [docs/SAVE_DESIGN.md](docs/SAVE_DESIGN.md); a música e os
sons, em [docs/AUDIO_DESIGN.md](docs/AUDIO_DESIGN.md); e a voz do mestre e as cenas, em
[docs/NARRATION_DESIGN.md](docs/NARRATION_DESIGN.md).

## Requisitos

- Godot 4.7 ou mais recente (no macOS: `brew install --cask godot`)
- Teclado para o jogador 1 e um controle para cada um dos demais

## Executar

Na primeira vez, e sempre que baixar mudanças, importe os recursos:

```sh
godot --headless --path . --import
```

Em uma cópia nova, essa primeira importação mostra erros sobre o tema e as fontes, porque
o Godot abre o tema antes de importá-las. Pode ignorá-los: não aparecem de novo.

Depois, inicie o jogo:

```sh
godot --path .
```

Também é possível abrir `project.godot` no editor e apertar F5.

Para ver a demonstração que deu origem ao visual do jogo, com entardecer e noite:

```sh
godot --path . --resolution 1920x1080 res://demos/village_look/village_look_demo.tscn
```

## Como jogar

Para começar: Nova campanha → Sala de jogadores → Heróis → Iniciar aventura.

Para voltar a uma aventura: Continuar aventura, ou Carregar campanha, e cada pessoa assume um herói.

| Ação | Teclado | Xbox | PlayStation |
| --- | --- | --- | --- |
| Mover e navegar | WASD ou setas | Analógico esquerdo ou direcional | Analógico esquerdo ou direcional |
| Entrar na sala, confirmar | Enter | A | X |
| Voltar, sair da vaga | Esc | B | Círculo |
| Falar, abrir, ler, examinar; responder | Enter ou Espaço | A | X |
| Tentar, ajudar e rolar o dado em um teste | Enter ou Espaço | A | X |
| Virar páginas | A e D, ou setas | Direcional ou analógico | Direcional ou analógico |
| Continuar da sala, concluir o nome | Enter | Start | Options |
| Abrir e fechar o diário | J ou Tab | Y | Triângulo |
| Abrir e fechar a mochila | I | X | Quadrado |
| Abrir e fechar o grimório | Q | LB | L1 |
| Mudar de aba na mochila, na loja e no grimório | Q e E | LB e RB | L1 e R1 |
| Organizar a mochila | J ou Tab | Y | Triângulo |
| Pausar a aventura | Esc | Start | Options |
| Em uma cena: próxima imagem | Enter ou Espaço | A | X |
| Em uma cena: pedir para pular | J ou Tab | Y | Triângulo |

- **Teclado e mouse são do jogador 1**, mesmo que ele também use um controle. Nos menus
  principal e de pausa, navegue com as setas ou com o mouse.
- **Na tela de heróis**, todos criam ou escolhem ao mesmo tempo, cada um no seu painel.
- **Nas conversas**, todos leem, mas só quem iniciou responde. O nome e a cor dessa pessoa
  aparecem na janela. O jogador 1 também pode clicar na resposta.
- **Quando o mestre narra** em uma janela, o grupo espera, e qualquer jogador passa as páginas. As
  narrações curtas aparecem em uma faixa e somem sozinhas.
- **Nos grandes momentos**, a história vira uma cena, com imagens e legendas. Ela anda sozinha. Para pular, todos
  precisam pedir; sozinho, aperte duas vezes. Depois das decisões, a cena espera cada um confirmar.
- **Quando o mestre pede um teste**, a janela mostra quanto cada herói soma ao dado. Quem aperta primeiro
  assume, e outro jogador pode ajudar, o que dá vantagem: rolam dois dados e vale o maior. Cada um rola só
  pelo próprio herói. Nos testes em grupo, todos rolam, e o grupo passa se ao menos metade passar. Falhar
  muda a história, mas não a encerra.
- **O diário** é do grupo: qualquer jogador abre, folheia e fecha. Ele guarda missões, anotações, os testes
  já feitos, com a conta de cada um, e as narrações. Confirme em uma delas para o mestre contá-la de novo.
- **A mochila** é de quem a abriu. Confirme em um item para usar, equipar, dar, dividir ou jogar fora. O
  ouro, as chaves e os itens de missão são do grupo, na última aba. O que aumenta ou piora com cada
  equipamento aparece ao lado.
- **O grimório** tem as magias e os talentos de quem o abriu: conjurar, escolher as que vai usar no dia e ler o
  que cada uma faz. Guerreiros e ladinos também têm o seu, só com os talentos.
- **As magias** gastam espaços, as bolinhas ao lado de cada nível. Os truques são livres. Fora da luta, dá para
  curar, iluminar uma caverna, sentir magia e mexer em objetos de longe.
- **Ao subir de nível**, uma janela mostra o que cada um ganhou e o que precisa escolher. As sugestões já vêm
  marcadas: em dúvida, é só confirmar.
- **Ao achar um tesouro**, todos escolhem juntos quem leva o quê, com esquerda e direita. O que ficar com o
  grupo pode ser pego depois.
- **As lojas** ficam na ferraria, na loja e na taverna. Fale com quem atende.
- **Nas lutas**, cada jogador comanda o próprio herói, na ordem da iniciativa. Escolha uma opção com o
  direcional e confirme; a explicação e a chance de acerto aparecem embaixo. Voltar desfaz a escolha, não a
  ação. Cada herói anda e faz uma ação por turno, e pode andar antes e depois dela.
- **Quem cai a 0** rola um dado a cada turno para resistir à morte. Um companheiro pode socorrê-lo.
- **A dificuldade** (História, Aventura ou Desafio) muda quantos inimigos aparecem e como lutam, nunca os
  dados. Escolha na sala, com J, Y ou Triângulo, ou na pausa. Vale a partir da próxima luta.
- **Para descansar**, acenda uma fogueira e use-a de novo para acampar, ou peça camas na taverna. Vida, espaços de
  magia e talentos não voltam sozinhos. O descanso só começa quando todos aceitam.
- **No descanso curto**, de 1 hora, cada um rola os dados de vida que quiser. São dois entre uma noite e outra.
- **No descanso longo**, o grupo dorme até de manhã e recupera tudo, uma vez por dia. No acampamento, cada um come
  uma refeição; na taverna, paga-se a noite, com jantar.
- **No acampamento**, dá também para conversar, mexer nas mochilas, trocar as magias preparadas, esperar o tempo
  passar e salvar. Qualquer jogador escolhe.
- **O dia passa** enquanto o grupo explora, e a luz muda. Nenhuma missão tem prazo.
- **A aventura se salva sozinha** nos momentos importantes, quando o grupo está livre. Para salvar na hora, use a
  pausa ou o acampamento. "Salvar e sair", na pausa, grava antes de voltar ao menu.
- **Ao continuar**, cada pessoa escolhe o seu herói com o controle que tiver. O herói de quem não veio acompanha o
  grupo, e o dono pode assumi-lo a qualquer momento com um controle livre.
- **Para mudar de lugar**, use uma porta ou siga uma trilha até a borda do mapa. O grupo viaja quando
  todos chegam perto, e um aviso diz quem falta.
- **Se um controle desconectar**, o personagem para e um aviso aparece. Aperte A ou X em
  qualquer controle livre para assumi-lo.
- **Tela cheia** fica nas configurações e na pausa. A escolha é lembrada.
- **O som** também fica nas configurações e na pausa: um volume para cada tipo, silenciar tudo e voltar ao padrão.
  Cima e baixo escolhem, esquerda e direita mudam, e a tela diz que música está tocando.
- **A narração** também: voz do mestre, volume dela, legendas, tamanho da letra e páginas que viram com a voz. Sem voz
  para ouvir, as legendas sempre aparecem. Na campanha de demonstração, o mestre fala todas as narrações.

## Personagens salvos

Um herói tem raça, classe, aparência, atributos e perícias. Os atributos começam com o conjunto padrão, e
dá para trocar pela compra de pontos. Vida, classe de armadura e proficiências são calculadas.

Heróis criados antes da versão 0.3.0 continuam na lista. Ao escolher um deles, defina só as perícias: o jogo
grava a ficha nova ao lado da antiga, que não é alterada.

Ficam em um arquivo por personagem, na pasta de dados do jogo:

| Sistema | Pasta |
| --- | --- |
| macOS | `~/Library/Application Support/Godot/app_userdata/RPG 2D/characters` |
| Windows | `%APPDATA%\Godot\app_userdata\RPG 2D\characters` |
| Linux | `~/.local/share/godot/app_userdata/RPG 2D/characters` |

## Aventuras salvas

Ficam em `saves`, ao lado da pasta dos personagens, um arquivo por aventura com a cópia anterior ao lado. Cada uma
leva os próprios heróis: nada do que acontece nela muda os personagens salvos. Em Carregar campanha, dá para
continuar, duplicar ou excluir. Um arquivo danificado nunca é apagado pelo jogo, que usa a cópia anterior.

## Campanhas

São pastas de arquivos JSON, sem código. A de demonstração, *O sumiço de Téo*, está em
`campaigns/missing_villager`. É uma história completa e curta: comece pela prefeita Helena, na praça, e siga
os objetivos do canto da tela. Há missões secundárias, um enigma, testes resolvidos nos dados, uma decisão
que muda o final e quatro lutas, todas com uma saída pacífica, além do que pode acontecer à noite. O grupo chega
ao nível 3, e qualquer classe termina a história, sozinha ou em grupo.

Para instalar outra campanha, ponha a pasta dela em `campaigns`, na pasta de dados do jogo. Com mais de uma, Nova
campanha pergunta qual.

Ao exportar o jogo, inclua `*.json` no filtro de arquivos que não são recursos. Sem isso, as
campanhas ficam de fora.

### Voz e ilustrações

As duas são feitas antes, por ferramentas de desenvolvimento que o jogo não usa:

```sh
python3 tools/voice/narrator.py status       # falas sem voz; para gerar, ver tools/voice/README.md
godot --path . res://demos/illustrations/illustrator.tscn -- missing_villager
```

## Testes

```sh
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
```

Os testes simulam controles, teclado e mouse, e gravam em uma pasta separada dos seus
personagens. O comando encerra com código 1 se algo falhar. Avisos sobre arquivos
inválidos e erros de evento e de campanha recusados são esperados: os testes os causam de
propósito.

O gerador de voz tem os próprios testes: `cd tools/voice && python3 -m unittest`.

Para adicionar uma suíte, crie em `tests/suites` um script que estenda `TestSuite`, com
métodos iniciados por `test_`. Para jogar a campanha de demonstração em um teste, estenda `DemoJourney`.

## Licenças

### Regras

This work includes material taken from the System Reference Document 5.1 ("SRD 5.1") by Wizards of
the Coast LLC and available at https://dnd.wizards.com/resources/systems-reference-document. The
SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License available at
https://creativecommons.org/licenses/by/4.0/legalcode.

O material foi resumido, traduzido e adaptado, como explica [docs/RPG_RULES.md](docs/RPG_RULES.md).

### Músicas e sons

Todos permitem distribuir o jogo, com crédito: CC0, CC BY ou OGA-BY. Cada autor, licença e endereço está em
[assets/audio/CREDITS.md](assets/audio/CREDITS.md), e o jogo mostra os autores em Créditos. Para trocar uma música, mude uma
linha em `data/audio/playlists`.

### Fontes e arte

As fontes Cinzel e Alegreya usam a SIL Open Font License, incluída em `assets/fonts`.

Os autores e as licenças da arte estão em [assets/CREDITS.md](assets/CREDITS.md) e, para a
demonstração, em [demos/village_look/art/CREDITS.md](demos/village_look/art/CREDITS.md). O jogo
mostra um resumo em Créditos, no menu principal.

A Tiny Swords tem duas versões com licenças diferentes. O jogo só pode usar a antiga, em CC0, como explica
`assets/CREDITS.md`.
