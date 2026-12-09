# Guia de criação de campanhas

Use o exemplo mínimo da [referência de formato](CAMPANHAS.md) para criar o manifesto, o primeiro
mapa e uma missão. Coloque o pacote em uma subpasta de `user://campaigns` para testá-lo localmente.
Ele aparece em **Nova campanha**. Para cada elemento, escolha um identificador estável, com letras
minúsculas, números e sublinhado.

## Conteúdo e progressão

- Escreva o início, os capítulos e a condição do encerramento no manifesto e nas narrações.
  Associe cada etapa às missões que o grupo pode progredir naquele momento.
- Use `layout` com caminhos relativos para cenários do pacote. Nomeie as entradas e os pontos
  de interesse. Confira as quatro posições de cada entrada.
- Use `places` e `roads` para a região. Associe os objetivos ao lugar que devem marcar e faça
  a descoberta depender da visita ou das condições declaradas.
- Combine condições, testes e efeitos para tornar possíveis mais de uma resposta e consequências
  para falhas. Antes de ligar uma missão principal a um teste, escreva também a saída se a
  rolagem falhar.
- Em falas com escolha coletiva, use `"group_vote": true` no nó. Cada vaga presente registra
  um voto. A opção mais votada é escolhida. Em empate, o grupo vota de novo.
- Um perigo pode usar regiões e testes para detecção e desarme. Aplique
  `{"damage": 4, "type": "piercing", "id": "perigo_a"}` no ramo que dispara o efeito.
  Esse dano de exploração usa as defesas dos heróis, deixa pelo menos 1 PV em quem está de pé e
  tem registro por identificador no salvamento. Use condições para dar feedback e controlar a
  disponibilidade das interações depois de cada resultado.
- Use recompensas com identificadores estáveis e condições para controlar repetição. Ligue as
  recompensas principais à progressão e confira a experiência de cada classe em diferentes
  tamanhos de grupo.

## Verificação

Abra o pacote pelo menu para executar a validação de conteúdo e referências. Percorra rotas
alternativas, inclusive falha em testes, derrota e retomada de partidas. Confira combate e economia
de recursos do nível 1 ao 5 com os tamanhos de grupo que a campanha suporta.

Use `demos/map_preview` para revisar entradas e pontos dos mapas e `demos/region_preview` para
conferir a região. A [ferramenta de voz](../tools/voice/README.md) gera e verifica faixas offline a
partir das narrações. Confira áudio e leitura também durante uma partida em janela.
