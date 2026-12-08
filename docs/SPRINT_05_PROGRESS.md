# Sprint 05: combate tático por turnos

Registro para retomar o trabalho de onde ele parou. O projeto está em [COMBAT_DESIGN.md](COMBAT_DESIGN.md).

## Situação

| Etapa | Situação |
| --- | --- |
| Preparação: documentos, testes (280 passam em `v0.3.0`) e pesquisa de arte | Pronta |
| 05.1 Motor | Pronto e testado |
| 05.2 Combate no cenário | Pronto e testado |
| 05.3 Ações | Prontas e testadas |
| 05.4 Criaturas | Prontas e testadas |
| 05.5 Inteligência dos inimigos | Pronta e testada |
| 05.6 Vida e morte | Pronta e testada |
| 05.7 Interface | Pronta, vista em 720p e 1080p |
| 05.8 Cooperação | Pronta e testada |
| 05.9 Integração narrativa | Pronta: quatro encontros, todos com saída sem luta, e descansos autorizados pela campanha |
| 05.10 Validação | Pronta |

## Último ponto seguro

A etiqueta `v0.4.0`, com 410 testes passando.

## Validação

| O quê | Resultado |
| --- | --- |
| Testes automáticos | 410, sem falhas nem erros |
| Campanha inteira | De 1 a 4 jogadores: só com lutas, só com saídas pacíficas e com sorte misturada em dados de verdade |
| Equilíbrio | 30 lutas simuladas para cada grupo, encontro e dificuldade |
| Janela real | Encontros, resumo e créditos em 720p; caverna com quatro heróis e créditos em 1080p |
| Cópia limpa do repositório | Importa, abre e passa nos mesmos testes |
| Personagens gravados | Arquivos idênticos aos de antes da sprint |
| Não feito | Teste com controles físicos: os botões são simulados |

## Limitações

- Sem magias e no nível 1, um mago sozinho perde a maioria das lutas em Aventura. As Sprints 06 e 07 mudam
  isso, e as quantidades serão revistas.
- O ponto de retorno vive só na memória, até a Sprint 08.
- Os dados de vida são gastos sozinhos no descanso curto.
- Falta comparar a arte da Tiny Swords com o arquivo do autor antes de publicar o jogo.

## Decisões

| Decisão | Motivo |
| --- | --- |
| Casa de 32 pixels, igual a 5 pés | Combina com o tamanho dos personagens e deixa 20×11 casas na tela com a câmera perto |
| Animações do mesmo gerador LPC dos heróis | Mesmo corpo, mesma paleta e mesmo contorno. Todas as peças têm licença OGA-BY ou CC0 |
| Armas e escudo em camadas próprias | A Sprint 06 troca o equipamento no desenho |
| A fuga dos inimigos depende da vida que resta ao bando, e não só de quantos caíram | Contra um herói sozinho há um só inimigo, que antes nunca fugia |
| Quantidades acertadas com 30 lutas simuladas para cada grupo, encontro e dificuldade | Com os heróis no nível 1, dois lobos venciam a maioria das duplas |
| Descansos só onde a campanha autoriza, uma vez cada | A Sprint 07 completa o contrato, e a 08 traz o acampamento |
| O que tapa alguém durante a luta fica transparente | Atrás de um pinheiro, só a barra de vida aparecia |
| Lobo e rato de outros autores, em CC-BY e OGA-BY | O gerador não tem quadrúpedes |
