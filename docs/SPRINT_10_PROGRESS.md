# Sprint 10: mestre narrador e experiência cinematográfica

Registro de cada etapa. O projeto está em [NARRATION_DESIGN.md](NARRATION_DESIGN.md).

| Etapa | Situação |
| --- | --- |
| 10.0 Preparação | Pronta |
| 10.1 Tecnologia de voz | Pesquisa pronta. Instalação à espera de autorização |
| 10.2 Identidade do narrador | Definida. Falta ouvir |
| 10.3 Motor de narração | |
| 10.4 Trilha sonora | |
| 10.5 Narração contextual | |
| 10.6 Campanhas independentes | |
| 10.7 Gerador de voz | |
| 10.8 Cenas | |
| 10.9 Introduções e encerramentos | |
| 10.10 Legendas e acessibilidade | |
| 10.11 Cooperativo | |
| 10.12 Salvamento | |
| 10.13 O sumiço de Téo | |
| 10.14 Configurações | |
| 10.15 Validação | |

## 10.0 Preparação

- Ponto de partida: tag `v0.8.0`, árvore limpa, 767 testes sem falhas.
- Cinco personagens e uma aventura salvos no computador, com a soma de cada arquivo anotada para conferir no fim.
- A narração já passava por um caminho só: o mestre pede, a história publica, a interface mostra uma por vez. A voz
  entra no fim dele, sem mudar o começo.

## 10.1 Tecnologia de voz

Três tecnologias comparadas pelas páginas dos projetos, com licenças, vozes e tamanhos. A recomendada é o Piper 1.9, com
a voz Cadu. As amostras publicadas foram medidas, não ouvidas.

**Bloqueio:** nenhum programa de voz está instalado, e instalar um precisa de autorização. São dois itens, em uma pasta
separada do sistema:

| O quê | Tamanho |
| --- | --- |
| `piper-tts` 1.9 e as dependências dele, do PyPI | Cerca de 100 MB |
| Voz `pt_BR-cadu-medium`, do repositório do projeto | 63 MB |

O resto da sprint não depende disso.
