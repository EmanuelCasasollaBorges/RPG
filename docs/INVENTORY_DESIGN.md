# Inventário, equipamento e comércio

Projeto da Sprint 06. As regras vêm do SRD 5.1 (2014), p. 62 a 74, 79, 206 e 358.

| Mochila | Ações de um item |
| --- | --- |
| ![](screenshots/bag.png) | ![](screenshots/bag_actions.png) |

| Loja | Divisão do tesouro |
| --- | --- |
| ![](screenshots/shop.png) | ![](screenshots/treasure.png) |

## Módulos

| Módulo | Responsabilidade |
| --- | --- |
| `data/items` | Os itens do jogo. Cada campanha pode ter os seus, na pasta `items` |
| `src/items` | Catálogo, mochila, equipamento, bolsa de moedas e estoque das lojas |
| `src/heroes` | A mochila de cada herói, quem pode usar o quê e `PartyGoods`, que faz toda troca fora da luta |
| `src/combat` | O que se faz com itens durante a luta |
| `src/story` | Entrega recompensas. `Market` faz compras e vendas e guarda o estado das lojas |
| `src/ui/inventory` | Janelas de mochila, divisão de tesouro e loja |

Armas e armaduras saíram do código e vêm do catálogo. `Weapons` e `Armor` continuam com as contas.

## Regras

- **Toda mudança passa por uma operação que confere antes e muda tudo de uma vez.** Nenhuma tela mexe em
  uma mochila. Duas pessoas agindo juntas são duas operações em sequência: a segunda vê o resultado da
  primeira.
- **Individual e comum.** Cada herói tem a sua mochila. O ouro, os itens de missão e as chaves são do grupo:
  ninguém fica preso porque a chave está com quem saiu. O tesouro ainda não dividido também fica na bolsa do
  grupo, e nada se perde se a janela for fechada.
- **Itens essenciais**, das categorias `key` e `quest`, não podem ser vendidos, descartados nem levados por
  uma só pessoa.
- **Carga:** Força × 15 libras (p. 79). A campanha pode desligar a conta.
- **O efeito de um consumível** é executado pelo motor de combate ou pelo herói, nunca pela tela.
- **Moedas:** o jogo usa peças de ouro e de cobre, 1 para 100, com o valor guardado em cobre. Vender rende
  metade do preço (p. 62).
- **Peso:** 1 libra vale 500 gramas.

## Janelas

- **Mochila:** quem a abre manda, e só mexe no que é seu ou do grupo. O lugar do corpo, a comparação e o
  peso ficam à vista. Um item com motivo para não servir mostra o motivo.
- **Loja:** quem conversou compra e vende. A janela mostra o desconto e o porquê dele.
- **Tesouro:** todos mandam ao mesmo tempo, uma linha por unidade. O que for pesado demais para alguém volta
  a ser oferecido. Com uma pessoa só, vai direto para a mochila.

Cada comando leva a posição e o item esperado. Se outra pessoa já tiver mexido ali, a operação é recusada em
vez de agir sobre o item errado.

## Preços

Cada loja tem regras de preço, com motivo, porcentagem e condições da campanha. Elas se somam, entre −50% e
+100%. Persuasão ou reputação serão condições a mais, sem mudar o comércio.

## Na luta

| Ação | Custo |
| --- | --- |
| Trocar de arma | A interação livre do turno. Guardar uma e sacar a outra conta como uma só |
| Arremessar o que está na mochila | A interação livre. A arma da mão continua nela |
| Pôr ou tirar o escudo | A ação (p. 64) |
| Atacar com a arma leve da outra mão | A ação bônus, sem somar o atributo ao dano |
| Beber, dar a alguém ao lado ou jogar um frasco | A ação |
| Vestir outra coisa | Não dá: leva minutos |

- Com uma arma de duas mãos, não há escudo. Com a outra mão vazia, a arma versátil usa as duas.
- Flechas e virotes se gastam, e metade se recupera depois de vencer. O que foi arremessado volta inteiro.
- Só reage quem tem com que: um arco na mão deixa apenas o golpe desarmado.

## Adaptações

| Adaptação | Motivo |
| --- | --- |
| Guardar e sacar contam como uma interação só | Trocar o arco pela espada não deve custar dois turnos |
| O clérigo começa com 3 azagaias, e não com uma besta | A besta exige as duas mãos, e ele usa escudo |
| O mago começa com uma besta leve | Até a Sprint 07, ele não tem truques |
| Antitoxina vale até o próximo descanso | O jogo não conta as horas |
| Um alimento por pessoa no descanso longo | Sem comer, o descanso não reduz a exaustão (p. 358) |

## Desenho do equipamento

A mão principal, o escudo e o tipo de armadura aparecem no personagem. Cada armadura usa a roupa da classe
que mais se parece com ela. Faltam desenhos para a arma da outra mão, mantos mágicos, botas, luvas e para
distinguir duas armaduras do mesmo tipo.

## Contrato para a Sprint 08

`Inventory`, `Equipment`, `Purse` e `ShopStock` têm `to_dict` e `load_dict`, só com dados simples. Nesta
sprint eles servem ao ponto de retorno do combate. Nada é gravado em disco, e o arquivo do personagem não
guarda equipamento.
