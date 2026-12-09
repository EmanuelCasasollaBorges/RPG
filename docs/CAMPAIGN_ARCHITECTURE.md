# Arquitetura de campanhas

Uma campanha é um pacote declarativo identificado pelo `id` de `campaign.json`. A tela Nova
campanha usa `CampaignLibrary` para descobrir pacotes em `res://campaigns` e
`user://campaigns`. Os pacotes do jogo têm precedência quando existe um identificador duplicado.

## Da seleção ao jogo

1. `CampaignLoader` lê o manifesto e suas coleções com `CampaignReader` e `CampaignSchema`.
2. `MapLayouts` lê os mapas declarados pelo pacote. `CampaignValidator` verifica referências,
   entradas, relações entre objetos e alcance. Recursos visuais e sonoros ausentes produzem avisos.
3. `World` carrega uma cena de mapa do catálogo do motor ou pede ao `MapBuilder` que monte o
   layout. O catálogo do jogo define os objetos de cenário que um pacote pode instanciar.
4. `Story` mantém objetivos, decisões, inventário, estado dos objetos, testes e diário.
   Os eventos alimentam o mestre automático, as janelas e os sistemas de som e assistências.
5. Os efeitos da campanha usam operações declaradas em `CampaignSchema.EFFECTS`. A campanha
   fornece dados e recursos locais. O motor executa as operações implementadas em GDScript.

## Persistência

`SaveKeeper` grava quando o estado da partida está estável. `SaveFormat` confere o estado
serializado e `SaveChecker` valida as referências contra a campanha instalada. O retrato inclui
mapa, heróis, resultados, decisões, recompensas, estradas visitadas, histórico de dados e tutorial.
Preserve identificadores de conteúdo entre versões. Uma mudança de identificador exige migração
quando o elemento pode aparecer em um retrato.

Layouts, voz gravada e ilustrações são carregados pelo jogo. A geração de voz ocorre no
desenvolvimento. A versão jogável usa os áudios que acompanham o pacote.

Veja também o [guia de criação](CAMPAIGN_CREATION_GUIDE.md) e a [referência de formato](CAMPANHAS.md).
