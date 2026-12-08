# Inventário, equipamento e comércio

Projeto da Sprint 06. As regras vêm do SRD 5.1 (2014), p. 62 a 74.

## Módulos

| Módulo | Responsabilidade |
| --- | --- |
| `src/items` | Catálogo, em `data/items`, e as regras de mochila, equipamento, bolsa do grupo e lojas |
| `src/heroes` | Liga a mochila e o equipamento de cada herói à ficha da partida |
| `src/ui/inventory` | Telas de mochila, distribuição de tesouro e loja |

Armas e armaduras saem do código e passam a vir do catálogo. `Weapons` e `Armor` continuam com as contas.

## Regras

- **Toda mudança passa por uma operação que confere antes e muda tudo de uma vez.** Nenhuma tela mexe em
  uma mochila. Duas pessoas agindo juntas são duas operações em sequência: a segunda vê o resultado da
  primeira.
- **Individual e comum.** Cada herói tem a sua mochila. O ouro e os itens de missão são do grupo: ninguém
  fica preso porque a chave está com quem saiu.
- **Itens essenciais** não podem ser vendidos, descartados nem consumidos fora da história.
- **Carga:** Força × 15 libras (p. 79). Configurável entre seguir a regra e não contar peso.
- **O efeito de um consumível** é executado pelo motor de combate ou pelo herói, nunca pela tela.
- **Moedas:** o jogo usa peças de ouro e de cobre, 1 para 100, com o valor guardado em cobre. Vender rende
  metade do preço (p. 62).

## Contrato para a Sprint 08

`Inventory`, `Equipment`, `GroupPurse` e `Shop` têm `to_dict` e `from_dict`, só com dados simples. Nesta
sprint eles servem ao ponto de retorno do combate. Nada é gravado em disco.
