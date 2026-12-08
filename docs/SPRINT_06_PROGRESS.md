# Sprint 06: inventário, equipamento e comércio

Registro para retomar o trabalho de onde ele parou. O projeto está em
[INVENTORY_DESIGN.md](INVENTORY_DESIGN.md).

## Situação

| Etapa | Situação |
| --- | --- |
| 06.1 Catálogo | Pronto: 84 itens. Armas e armaduras conferidas com as tabelas do SRD |
| 06.2 Inventário | Pronto e testado |
| 06.3 Equipamento | Pronto, com a arte que falta listada em INVENTORY_DESIGN |
| 06.4 Consumíveis | Prontos, na luta e fora dela |
| 06.5 Tesouros | Prontos: recompensas, baús e divisão entre quem joga |
| 06.6 Comércio | Pronto: ferraria, loja de equipamento e poções |
| 06.7 Interface | Pronta, vista em 720p e 1080p |
| 06.8 Integração | Pronta: chaves, ferramentas, pagamento, refeições e recompensas na campanha |
| 06.9 Validação | Pronta |

## Último ponto seguro

A etiqueta `v0.5.0`, com 482 testes passando.

## Validação

| O quê | Resultado |
| --- | --- |
| Testes automáticos | 482, sem falhas nem erros |
| Duplicação de itens | 1.500 trocas sorteadas entre quatro heróis, o grupo e uma loja: nada surge, some ou fica negativo |
| Campanha inteira | De 1 a 4 jogadores, só com os botões, com lojas, chave e divisão do tesouro |
| Par que negocia | Compra, vende, equipa, bebe uma poção, divide o tesouro e paga o pedágio, só com os botões |
| Janela real | Mochila, ações, loja e tesouro em 720p e 1080p; criação com quatro jogadores em 720p |
| Cópia limpa do repositório | Importa, abre e passa nos mesmos testes |
| Personagens gravados | Arquivos idênticos aos de antes da sprint |
| Não feito | Teste com controles físicos: os botões são simulados |

## Limitações

- Faltam desenhos para a arma da outra mão, mantos, botas e luvas.
- O estoque, o ouro e as mochilas vivem só na memória, até a Sprint 08.
- Nenhuma loja muda o preço por persuasão: o formato já permite, mas a campanha não usa.

## Decisões

| Decisão | Motivo |
| --- | --- |
| Ouro do grupo, e não de cada um | Na mesma sala, dividir moedas só atrasa a compra. O SRD não obriga nenhuma das formas |
| Chaves e itens de missão na bolsa do grupo | Ninguém fica preso porque a chave está com quem saiu |
| Todo comando leva o item esperado | Duas pessoas podem agir no mesmo quadro sem trocar de item por engano |
| Tesouro dividido em uma janela que todos comandam | É uma conversa do grupo, não de quem abriu o baú |
| Sem tocar no arquivo do personagem | O equipamento é desta partida. A Sprint 08 decide o que fica |
