# Primeira experiência e meta (Etapa 9)

GDD seção 2 ("Primeiros 2 minutos"), seções 12 e 13 e passo 9 da seção 16. Números e textos do
tutorial em `shared/Config/Tutorial`; ganhos offline em `shared/Config/Economy`.

## Tutorial

| Passo (`data.Tutorial.Step`) | O que o jogador faz | Avança quando |
|---|---|---|
| `Hunt` | Sai da base, segue a seta até o montinho no Deserto, joga a isca, arpoa o Zorp | captura |
| `Unload` | Volta e usa o Painel de Descarga | um alien entra numa câmara |
| `Collect` | Usa o Painel de Coleta | recolhe Gosma |
| `Runner` | Segue o segundo sinal: um Uncommon corredor (Mimi Tentáculo) | captura um corredor |
| `Done` | Fim | |

- As regras são puras (`Logic/Tutorial`); `TutorialService` guarda o passo, põe o montinho e
  replica `TutorialStep` no Player. `TutorialController` só desenha: seta no chão (caminho em
  `Logic/Guide`, que sai pela porta e contorna a base), balão curto, câmara vazia piscando,
  bocejo, confetes.
- **Montinho particular** (`HuntService:CreatePrivate`): raio 400, atrás do terreno do dono; só o
  dono vê o sinal, joga isca e arpoa. A isca nele não é gasta (vale até com estoque zero) e o
  alien sai em 1,2 s. Não conta nos limites de esconderijos.
- **Primeiro puxão** impossível de falhar: 4 s, sem tranco (`Context.Safe` em `Logic/Minigames`).
  O do corredor já pode falhar; se falhar, o montinho volta.
- **PULAR** (dois toques) encerra o tutorial a qualquer momento (`TutorialSkip`, sem argumentos).
- Quem já jogava antes (alguma captura, algum alien ou 5 min de jogo) entra em `Done` na
  migração do perfil (v6).
- "A porta abre sozinha": no greybox a porta destrancada já fica aberta; não há o que animar.
- A proteção de 15 minutos do novato já tinha vindo na Etapa 7.

## Câmara de Mutação do novato

- Fechada nos 5 primeiros minutos de jogo (`Logic/Tutorial.Mutation`); usar o console antes disso
  mostra na tela quanto falta.
- Depois, a primeira mutação é grátis e sai Radioativo. Só vale em alien sem mutação, para nunca
  piorar. Veteranos não são afetados.

## Ganhos offline

- Ao carregar o perfil, `OfflineService` paga 50% da produção das câmaras pelo tempo desde o
  último salvamento, com teto de 4 h, no relógio do servidor. Ausências de menos de 60 s não
  contam. A Gosma que já estava no painel continua lá (`Logic/Offline`).
- O pagamento é imediato; a janela "Enquanto você estava fora..." só conta o que houve, com a
  travessura de até 3 aliens conforme o jeito de fugir.

## Catálogo

- Botão CATÁLOGO (toque) ou tecla K: 16 espécies × 8 estados (Normal e 7 mutações). O que falta
  aparece como "?" e a espécie nunca vista, como "???".
- Captura, `/alien`, roubo concluído e resultado de mutação registram. A mutação só entra quando
  a roleta termina. Perfis antigos recebem o que já têm.
- Replicado no Player: `Catalog_<Especie>` (um bit por estado).

## Testar

| Comando | Efeito |
|---|---|
| `/tutorial` | Mostra o passo e o estado da Câmara de Mutação |
| `/tutorial reiniciar` | Volta ao começo (e zera o tempo da Câmara) |
| `/tutorial pular` | Encerra |
| `/tutorial mutacao` | Libera agora a mutação grátis |
| `/fora <minutos>` | Finge que você saiu há esse tempo |

Num lugar sem DataStore (`tools/teste-local.project.json`) todo Play é um jogador novo.

### Resultado (04/12/2026)

No Studio, em um lugar local, com um jogador. O personagem foi levado por script ao longo do
caminho da seta; parte dos comandos de puxão foi enviada direto pelas remotes.

- PC, do começo ao fim: nasce dentro da base, seta, isca grátis, Zorp, primeiro puxão, descarga,
  coleta, corredor com captura perfeita, mutação grátis liberada sozinha aos 5 min (Radioativo,
  2 → 3 Gosma/s), Catálogo (3/128) e ganhos offline (4 h × 3/s × 50% = 21,6 mil).
- Simulador de celular (Samsung Galaxy A06): textos de toque, bocejo, puxões, balão entre o
  analógico e o botão de puxar, PULAR, Catálogo e janela de ganhos offline.
- Ida da base ao primeiro montinho: cerca de 10 s andando.

Corrigido durante o teste: personagem nascendo no meio do mapa (falha anterior à etapa); botão de
som sob o analógico; aviso do Catálogo atrás do cartaz de captura; tempo de ausência no formato
de relógio; balão sobre o alien no puxão; aviso da Câmara fechada indo só para o chat.

Falta testar: **uma pessoa que nunca jogou capturar o primeiro alien em menos de 60 s sem ajuda**
(é o teste da etapa no GDD; desde a abertura de `docs/HISTORIA.md`, os 60 s contam depois dela),
celular de verdade, vários jogadores, ganhos offline saindo e
voltando num servidor publicado e o som.
