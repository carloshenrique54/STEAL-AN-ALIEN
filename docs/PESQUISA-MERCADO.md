# Pesquisa: jogos famosos do Roblox e ideias para STEAL AN ALIEN!

Data: 2026-12-02. Base: GDD de 30/11/2026 + buscas na web. Fontes de blog/fã-site são de
qualidade mista; nada aqui traz números de retenção (esses só existem nas métricas do próprio
Roblox). Itens marcados *(conhecimento geral)* NÃO vêm das buscas e devem ser validados.

## O que as fontes dizem

- **Steal a Brainrot** (DoBig Studios / SpyderSammy): loop de comprar, produzir, proteger e roubar;
  rebirth; eventos com personagens exclusivos; eventos de fim de semana ("Admin Abuse")
  compartilhados com Grow a Garden; pico de 25,4 mi de jogadores simultâneos (out/2025).
  Wikipedia: https://en.wikipedia.org/wiki/Steal_a_Brainrot
- **Grow a Garden**: clima global no servidor (chuva, etc.) que dá mutações às plantas;
  pets com sistema de sorteio (gacha); eventos sazonais com pets e missões. Fontes divergem
  sobre troca entre jogadores (uma diz que só existe presente).
- **Tycoons/colecionáveis em geral**: rebirth como base da retenção (reiniciar por multiplicador
  permanente, custo exponencial); recompensa diária crescente; pets que dão bônus; troca.
- **Monetização (guias 2026)**: Passes (permanentes) + Developer Products (consumíveis);
  entrada barata (25–100 Robux), intermediário 300–800; pacotes em 3–4 faixas com a do meio
  vendendo mais; maior erro = vender poder sobre quem não paga. O Roblox fica com 30%.
- **Itens aleatórios pagos** (doc oficial): vale também para moeda do jogo comprada com Robux;
  exige mostrar as chances reais em %, somando 100%; modificadores de sorte devem ser
  explicados antes da compra e mostrar a chance ajustada ao vivo; é preciso bloquear a troca
  para usuários não elegíveis (PolicyService).
  https://create.roblox.com/docs/production/monetization/paid-random-items
- **Creator Rewards** (substituiu o pagamento por tempo de Premium em jul/2025): paga 5 Robux
  por "Active Spender" que fica pelo menos 10 min, se o jogo for um dos 3 primeiros que ele
  visita no dia. Favorece sessões longas e retorno diário.
  https://create.roblox.com/docs/creator-rewards

## Pontos de atenção (risco real)

1. **Mutação paga em Gosma pode virar "item aleatório pago".** O GDD não vende mutação por
   Robux, mas o "Pacote de Gosma" (Robux → Gosma) e a Câmara de Mutação (Gosma → resultado
   sorteado) formam um caminho indireto, que a doc oficial cobre. Mitigação barata: mostrar
   as chances (40/22/15/12/6/4/1%) no painel da máquina, e se um dia houver "sorte" paga, a
   chance ajustada ao vivo. Confirmar o texto atual da política antes do lançamento.
2. **Isca = modificador de sorte.** Compra em Gosma, mas o mesmo cuidado de transparência
   vale: mostrar no seletor o efeito ("Rare+ 2×") e, idealmente, as chances.
3. **Troca entre jogadores**: não existe no GDD e deve continuar assim para 9–16 anos
   (golpes, regras de elegibilidade). Se entrar, só presente com limites.

## Ideias, por custo e encaixe no GDD

| Ideia | Origem | Custo | Quando |
|---|---|---|---|
| Recompensa diária (7 dias, mutação grátis no 7º) | tycoons / GDD já cita | Baixo (dados + 1 tela) | Antecipar para a Etapa 9 (hoje "depois") |
| Mostrar chances na Câmara de Mutação e nas iscas | política Roblox | Baixo | Etapa 6 |
| Clima/modificador global de servidor (ex.: "Chuva Radioativa" = mutações grátis, já é a Tempestade Radioativa) | Grow a Garden | Baixo se o agendador de eventos for genérico | Etapa 8: projetar o agendador como "modificadores temporários" |
| Eventos de fim de semana sincronizados (mutação 3× mais provável) | Brainrot/Garden | Médio | Já no GDD (Mutagênese Global); manter |
| Reinício Científico (rebirth) mais cedo | tycoons | Médio | Pós-Etapa 9; nível 5 em 60 h é longo demais para ser o único gancho |
| Ranking (maior Gosma/s do servidor) | fontes citam leaderboards | Baixo | Pós-MVP, é barato |
| Estoque rotativo na loja de iscas com timer (reabastece a cada X min) *(conhecimento geral)* | Garden | Baixo | Depois da Etapa 5; motivo de voltar |
| Bônus por jogar com amigos no servidor *(conhecimento geral)* | gênero | Baixo | Pós-MVP |
| Visitar a base de um amigo em modo "só olhar" (pilar 2 do GDD) | GDD | Médio | Pós-Etapa 7 |
| Coleta automática (gamepass) | GDD | Baixo | Monetização |

## Monetização: o que a pesquisa muda

- Manter a regra do GDD: nada de Arpão/Detector/Mochila/iscas por Robux.
- "2× Gosma" segue fora do MVP (é o mais pay-to-win; decidir com dados).
- Faixas de preço do GDD (49–499 R$) estão coerentes com as guias; oferecer o Pacote de Gosma
  em 3–4 faixas, com a do meio destacada.
- Pelas regras do Creator Rewards, sessões de 10+ min e volta diária valem dinheiro: reforça
  recompensa diária, eventos a cada 10–12 min e ganhos offline como motivo de retorno.
