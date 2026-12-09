# Tutorial contextual

O cartão apresenta explicações ao longo da aventura. Cada vaga guarda seu nível de assistência e
as dicas que viu no salvamento da campanha. A dificuldade dos encontros tem configuração própria.

- **Iniciante** recebe explicações das regras e dos controles do jogo.
- **Familiarizado** recebe explicações sobre o funcionamento do jogo.
- **Experiente** consulta as dicas pelo Guia do diário.

A assistência pode ser ajustada na pausa. O Guia reúne todas as dicas. Os nomes dos botões são
resolvidos conforme os dispositivos presentes, e os testes com dificuldade oculta preservam o sigilo.

Os gatilhos ficam em `src/tutorial/tip_triggers.gd`. O catálogo comum fica em `data/tips/tips.json`.
Uma dica na fila só entra no histórico quando o cartão a apresenta. O cartão usa uma fila curta
para preservar a leitura e deixa uma dica excedente disponível para a próxima ocorrência.

O gerador de voz trabalha antes da distribuição. O jogo usa as faixas prontas em
`data/tips/voice/pt_BR` pelo mesmo sistema de narração das campanhas.
