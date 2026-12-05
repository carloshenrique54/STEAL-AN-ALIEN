# Minigames de captura

Decisão de 2026-12-03: o puxão único do GDD (seção 9, passo 4: segurar "Puxar" e soltar nos
trancos) foi substituído por **um minigame por comportamento de fuga**. Cada comportamento pede
uma tática, e a raridade deixa o mesmo minigame mais longo ou mais rápido.

| Comportamento | Minigame | Como se joga | Como se perde |
|---|---|---|---|
| Dorminhoco | Não acorde | Segurar enche a captura e o barulho; soltar acalma | Barulho cheio, ou 3 s sem puxar |
| Corredor | Cabo de guerra | O alien corre para um lado; puxar para o oposto | 3 s sem puxar para o lado certo |
| Saltador | Tempo certo | Tocar quando o alien bate no chão | 4 toques fora de hora, ou 5 pulos sem acertar |
| Brutamontes | Queda de braço | Tocar rápido; parar quando o cabo fica vermelho | Tocar no tranco (derruba o caçador), ou parar demais |
| Teleportador | Cadê ele? | Ver o alien piscar entre 3 pontos e escolher onde parou | Duas vidas: erro ou falta de resposta |
| Flutuante | Equilíbrio | Segurar sobe o marcador, soltar desce; ficar na faixa | 5 s seguidos fora da faixa |

## Regras comuns

- Dificuldade: `Harpoon.Pull[raridade]` (`Seconds` = tamanho da barra, `Jerks` = dificuldade).
  Do Rare para cima o salto é grande de propósito (pedido do playtest). Além disso, nos raros a
  tolerância do tranco encolhe, o tempo para responder no Cadê ele? diminui e a faixa do
  Equilíbrio ganha um balanço extra.
- Preparo de `Minigames.PrepSeconds` antes de valer: toques e escolhas são ignorados; segurar
  um comando já vale quando começar.
- Captura perfeita (nenhum erro) paga na hora `Harpoon.PerfectBonusFraction` do valor de venda.
- Quadro na tela (desenho da carta, `client/Minigames/Board`): figura 3D do alien, nome, raridade,
  minigame com o próprio alien, barra que vai do vermelho ao verde e a instrução na faixa amarela do
  BIP; selos de acerto e erro e cartaz do resultado (ver `PESQUISA-MINIGAMES.md`).
- A força do Arpão (`Harpoon.PowerByLevel`) multiplica o avanço da barra.
- Nenhum puxão passa de `Harpoon.MaxPullSeconds`.
- Não há aviso de "solte agora": o sinal vem do mundo (o alien, o cabo vermelho).

## Controles

| | Celular | Teclado e mouse |
|---|---|---|
| Segurar ou tocar | botão PUXAR | E ou botão do mouse |
| Cabo de guerra | ◀ e ▶ | Q e E |
| Cadê ele? | três quadros | 1, 2, 3 ou clique |

## Código

- Regras: `shared/Logic/Minigames` (pura, `tests/minigames.spec.luau`); valores em
  `shared/Config/Minigames`.
- Rede: o cliente manda só `PullInput(0..3)`. O servidor (`HarpoonService`) simula com o relógio
  `Workspace:GetServerTimeNow()` e envia `PullStarted(alien, comportamento, setup, estado)`,
  `PullProgress(progresso, estado)` e `PullEnded(resultado, perfeita, bônus)`.
- Latência: nos minigames de tempo certo o servidor desconta metade do ping que ele mesmo mede,
  até `Minigames.MaxLagSeconds`.
- Cliente: `MinigameController` (barra, cabo, comandos) e `client/Minigames/Views` (desenho de
  cada um). A pose do alien no minigame passa por `client/State/AlienPose`.

## Limite conhecido

O cliente precisa receber o ritmo dos pulos e a sequência de pontos para desenhá-los, então um
trapaceiro com script conseguiria jogar esses minigames sozinho. O servidor continua controlando
tempo, alcance e recompensa; se isso virar problema, limitar capturas por minuto.
