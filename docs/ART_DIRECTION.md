# Direção de arte

Identidade visual do jogo, de onde vem a arte e o que ainda falta.

O estilo foi aprovado em 07/12/2026 na demonstração `demos/village_look/` e já está no jogo:
personagens, vila, câmera, luz e interface.

![Aventura](screenshots/adventure.png)

| Menu principal | Sala de jogadores |
| --- | --- |
| ![](screenshots/menu.png) | ![](screenshots/lobby.png) |

| Heróis | Conversa |
| --- | --- |
| ![](screenshots/heroes.png) | ![](screenshots/dialogue.png) |

No jogo, a vila e a floresta seguem a hora da aventura, e o acampamento, a luz da mesma hora:

| Vila à noite | Acampamento ao entardecer |
| --- | --- |
| ![](screenshots/village_night.png) | ![](screenshots/camp_dusk.png) |

As luzes nasceram na demonstração:

| Entardecer | Noite |
| --- | --- |
| ![](../demos/village_look/screenshots/dusk.png) | ![](../demos/village_look/screenshots/night.png) |

## O que a arte anterior tinha de errado

| Antes | Efeito |
| --- | --- |
| Personagens com um quadro por direção | Deslizam pelo mapa, sem andar nem respirar |
| Um tile por tipo de terreno | Bordas retas e repetição evidente |
| Água parada | Parece um piso azul |
| Casas vistas de cima | Sem altura, fachada ou sombra |
| Pouca vegetação | Mapa vazio |
| Nenhuma luz | Sem hora do dia nem clima |
| Zoom contínuo da câmera | Pixels de tamanhos diferentes na mesma tela |

## Identidade

Um conto medieval acolhedor: cores vivas, contorno escuro, formas arredondadas e luz quente
contra sombras azuladas. O que buscamos em cada referência:

- **Eastward:** densidade de detalhes e luz que dá clima a cada lugar.
- **Sea of Stars:** hora do dia que muda a cor da cena inteira e água viva.
- **Children of Morta:** luzes pontuais à noite e sombras que assentam os objetos.
- **Secrets of Grindea:** leitura clara com vários personagens na tela.

### Perspectiva e escala

- Vista de cima em 3/4: todo objeto mostra a fachada e o topo.
- Tiles de 64×64. A vila tem 32×21.
- Personagens em quadros de 64×64, com cerca de 50 pixels de altura e os pés na linha 60.
- Um pixel da arte vale uma unidade do mundo. Só o balão de conversa é ampliado, para ser visto de
  longe.
- A origem de cada objeto fica na base, para que a ordem de desenho siga a posição no chão.

### Resolução

Com o grupo reunido, cada pixel da arte ocupa um número inteiro de pixels da tela:

| Tela | Ampliação | Mundo visível |
| --- | --- | --- |
| 1280×720 | 2× | 640×360 |
| 1920×1080 | 2× | 960×540 |
| 2560×1440 | 3× | 853×480 |
| 3840×2160 | 4× | 960×540 |

Quando alguém se afasta, a câmera recua e mostra 1280×720 do mundo em qualquer tela. Em 1080p, isso
amplia 1,5×, e os pixels ficam levemente irregulares. O mesmo vale para as molduras da interface,
sempre desenhadas em 1280×720.

### Paleta

| Uso | Cores, da sombra para a luz |
| --- | --- |
| Contorno | `#161C2E`; nos personagens, `#1B1A2C` |
| Grama | `#679175` `#79A863` `#9BB94E` `#BFBA5B` |
| Água | `#328497` `#47ABA9` `#9BE0CF` |
| Madeira | `#866353` `#B48355` `#DAB570` |
| Pedra e telhados azuis | `#435B7D` `#448E9F` `#5AB9BB` |

Cada material dos personagens usa seis tons. As sombras puxam para o roxo e as luzes, para o
amarelo; nunca se escurece uma cor só com preto.

| Material | Tons |
| --- | --- |
| Pele: clara | `#2A1A2E` `#8A4A4A` `#C98262` `#EAB08A` `#F8D3AE` `#FFE9CC` |
| Pele: rosada | `#2A1A2E` `#8F4650` `#CC7A68` `#E8A48C` `#F6C8AC` `#FFE2CA` |
| Pele: dourada | `#2A182A` `#74403A` `#B0703F` `#D69A58` `#EFC07C` `#FBE0A8` |
| Pele: morena | `#24162A` `#5E3038` `#8F5038` `#B87548` `#D89A64` `#EEBD88` |
| Pele: negra | `#1E1226` `#3F2230` `#643830` `#8A5238` `#AA6E46` `#C88E62` |
| Pele: retinta | `#170F20` `#2C1A28` `#47282C` `#643C32` `#82543E` `#A27452` |
| Cabelo: castanho | `#221426` `#4A2830` `#704034` `#96603C` `#BA844C` `#DCAC70` |
| Cabelo: preto | `#14121E` `#1C1B2A` `#28283E` `#383A54` `#4E5274` `#7478A0` |
| Cabelo: loiro | `#3A2230` `#8A5430` `#C08838` `#E4B450` `#F6D878` `#FFF0AC` |
| Cabelo: ruivo | `#2A1428` `#6E2430` `#A83C2C` `#D8602C` `#F08C40` `#FFC070` |
| Cabelo: grisalho | `#26243A` `#45445E` `#66667F` `#8A8BA0` `#AEB0C0` `#D2D4DC` |
| Cabelo: branco | `#3A3A54` `#8488A0` `#B4B8C8` `#D8DCE2` `#F0F2F0` `#FFFFFF` |
| Roupa: vermelha | `#2A1228` `#5E1C3A` `#962C40` `#C8443E` `#E8704C` `#F8A468` |
| Roupa: azul | `#141838` `#22366E` `#2F58A0` `#3F80C4` `#64AEDE` `#A4DAF0` |
| Roupa: verde | `#14222E` `#1F4640` `#2C6C48` `#4C9448` `#84BC50` `#C4DC74` |
| Roupa: amarela | `#3A2030` `#80482E` `#B87A30` `#E0AC40` `#F4D460` `#FFF4A0` |
| Roupa: roxa | `#1E1438` `#42286A` `#683C90` `#9058AC` `#B880C8` `#E0B0E0` |
| Roupa: laranja | `#2C1428` `#6E2C30` `#AA4C2C` `#DC762E` `#F4A048` `#FFD088` |
| Roupa: cinza | `#1C1C30` `#3A3C54` `#5A5E76` `#80869A` `#AAB0BC` `#D8DCDC` |
| Roupa: branca | `#3A3048` `#7A6A78` `#AA9890` `#D4C4A8` `#F0E4C4` `#FFFBE8` |
| Equipamento: couro | `#20142A` `#4A2C34` `#6E4438` `#926040` `#B4824E` `#D8AC70` |
| Equipamento: aço | `#1E2038` `#3C4462` `#5E6C8A` `#8A9CB0` `#B8CCD2` `#EEF6EE` |
| Equipamento: creme | `#3A3048` `#7A6A78` `#AA9890` `#D4C4A8` `#F0E4C4` `#FFFBE8` |
| Equipamento: azul-noite | `#121426` `#1E2440` `#2E3A5C` `#445478` `#627898` `#90A8BC` |

Os tons de pele, cabelo e roupa ficam em `assets/characters/palette.png`, nesta ordem.

### Luz e sombra

- A luz vem da esquerda. Cada objeto projeta a própria silhueta para a direita. Todas as
  sombras ficam em um grupo único, para não escurecerem ao se cruzar.
- A cor do ambiente define a hora: branco quente de dia, laranja ao entardecer e azul à noite.
- Janelas, portas e fogueiras acendem ao entardecer. A luz artificial é sempre quente.
- Dentro das casas, a cor é morna e escura o bastante para lareiras e tochas aparecerem. Na caverna, é
  azulada, e cada personagem carrega uma luz.
- Os valores estão em `src/world/light/map_light.gd`.

### Movimento

- Personagens: 8 quadros de caminhada, a 14 por segundo na velocidade máxima, e 2 de repouso, em
  quatro direções.
- Cenário: 10 quadros por segundo no fogo, na espuma e nos animais, e 5 nas árvores.
- Vento e água se movem em pixels inteiros. Cópias do mesmo objeto começam em quadros
  diferentes.

### Interface

- Pergaminho nos painéis, fitas nos títulos, pedra nos botões e moldura dourada nos retratos.
- O item selecionado fica azul e ganha um marcador: uma seta nas listas e cantos em volta dos botões.
- Fitas e placas com a cor do jogador indicam de quem é cada parte. A fita dos moradores é roxa, que
  não é a cor de ninguém.
- O fundo dos menus é a própria vila ao entardecer.
- Cinzel nos títulos e Alegreya nos textos. As letras não são em pixels, para continuarem legíveis de
  longe.
- Valem as regras de TV descritas em [ARQUITETURA.md](ARQUITETURA.md#interface-para-televisão).

## Arte avaliada

| Pacote | Licença | Avaliação |
| --- | --- | --- |
| [Tiny Swords](https://pixelfrog-assets.itch.io/tiny-swords), versão antiga | CC0, no nome do arquivo que o autor publica | **Adotado no cenário e na interface.** Os personagens ficam de fora: a caminhada só tem vista lateral e eles não permitem trocar pele, cabelo e roupa |
| Tiny Swords, versão atual | Uso comercial livre; proíbe redistribuir os arquivos | Mais completo, mas os arquivos não podem ir para um repositório público |
| [Liberated Pixel Cup](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator) (LPC) | Varia por peça | **Adotado nos personagens.** São camadas, como no criador do jogo. Só usamos peças CC0 ou OGA-BY |
| [Tent Rework](https://opengameart.org/node/77510), de Jordan Irwin | OGA-BY 3.0 | **Adotada nas barracas do acampamento.** Tem a escala e a perspectiva do LPC |
| [LPC Revised](https://github.com/ElizaWy/LPC) | OGA-BY 3.0 | **Adotado nos objetos da campanha e nos interiores.** Tem a escala dos personagens. Ficam de fora as folhas sem autor e licença indicados |
| [Mana Seed](https://selieltheshaper.weebly.com/user-license.html) | Uma compra por jogo | Excluído: a licença proíbe projetos com IA generativa, inclusive no código |
| Cainos, Pixel Art Top Down – Village | Não confirmada | Pago (US$ 29,99 nos resultados de busca). Alternativa para mais construções |

A origem de cada imagem está em `assets/CREDITS.md`. As peças do LPC
receberam as cores e o contorno acima, para combinarem com o cenário.

**Licença da Tiny Swords:** a página do autor lista o arquivo `TS_old version_CC0 Licensed` (conferida em
dezembro de 2026). As imagens do jogo vieram de uma cópia pública desse pacote. Falta comparar as duas
antes de publicar o jogo, porque o site só entrega o arquivo pelo navegador.

## Ferramentas avaliadas

Nada foi instalado nem contratado. Os preços são os encontrados na pesquisa.

| Ferramenta | O que faz | Avaliação |
| --- | --- | --- |
| [PixelLab MCP](https://www.pixellab.ai/mcp) | Gera personagens, animações e tiles por IA | **Melhor opção para as lacunas.** Os [termos](https://www.pixellab.ai/termsofservice) permitem uso comercial. Tem teste grátis; planos de US$ 12 a 50 por mês, segundo terceiros |
| [Pixel Art Studio](https://apify.com/indielord/pixel-art-studio-mcp) | O assistente desenha pixel a pixel por código | Não recomendado: é o método que o projeto quer evitar, e é pago por uso |
| [pixel-plugin](https://github.com/willibrandon/pixel-plugin) e [aseprite-mcp](https://github.com/diivi/aseprite-mcp) | Controlam o Aseprite | Úteis para retoques. Exigem o Aseprite, que é pago |
| [godot-mcp](https://github.com/Coding-Solo/godot-mcp) e similares | Controlam o editor do Godot | Dispensáveis: não criam arte, e o projeto já roda o Godot pela linha de comando |

## Ilustrações das cenas

São cenas do próprio jogo, montadas por `demos/illustrations`: mapa, hora, luzes, personagens e animais, em 1920 por 1080. A
largura mostrada é de 480, 640 ou 960 pixels do mapa, para cada pixel da arte virar um número inteiro de pixels. Durante a
cena, a câmera se aproxima e os pixels ficam levemente irregulares, como no zoom afastado do mapa.

Para quem criar outras: pouca gente por imagem, o assunto longe da faixa das legendas, e luz que conte a hora. Nunca use
imagens de filmes, jogos ou livros.

## Lacunas

- **Ilustrações:** mostram os personagens de longe. Não há rostos de perto nem poses próprias, como Téo encaixando o
  coração. Pinturas feitas à mão podem tomar o lugar delas sem mudar o jogo.
- **Objetos da vila:** poço e barracas.
- **Interiores:** prefeitura.
- **Acampamento:** há um só cenário, a clareira. Sentados, os heróis deixam de lado as armas, o escudo e a capa,
  porque o LPC não tem essas peças na pose. A barraca é uma só, com a frente na cor de cada jogador.
- **Personagens:** as peças de chapéu de mago e manto encontradas são CC-BY-SA, que obriga a
  compartilhar as modificações sob a mesma licença. O moicano foi recortado de outro penteado. Anão e
  Halfling usam o corpo comum, mais baixo, com as pernas cobertas em parte.
- **Ainda provisórios:** o anel dos jogadores, o balão de conversa e o escudo da sala.
