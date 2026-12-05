# STEAL AN ALIEN!

## Sobre o projeto
Jogo multiplayer de Roblox (8 jogadores por servidor, mobile primeiro, 9–16 anos)
de coleção e roubo. Cada jogador comanda um laboratório secreto, caça aliens
escondidos pelo mapa (Detector → Isca → Arpão → puxão), faz experimentos para
mutá-los e invade laboratórios de outros jogadores para roubar espécimes.

Fonte de verdade do design: o GDD "STEAL AN ALIEN! — Game Design Document"
(fora do repositório). Em caso de conflito, o GDD vence; registre decisões
técnicas em `docs/`.

## Tecnologias
- Roblox Studio, Luau, Rojo, Git e GitHub (setup em `docs/SETUP.md`)
- Ferramentas via Rokit (`rokit.toml`): rojo, wally, selene, stylua, lune, luau-lsp
- Pacotes via Wally (`wally.toml` → `Packages/`, fora do Git): Fusion (UI)

## Estrutura
- `src/server` → ServerScriptService.Server — `init.server.luau` carrega `Services/`
- `src/client` → StarterPlayerScripts.Client — `init.client.luau` carrega `Controllers/`
- `src/shared` → ReplicatedStorage.Shared — `Config/` (tabelas de dados), `Logic/`
  (lógica pura, sem serviços do Roblox, testável com Lune), `Net/` (remotes), `Util/`, `Visual/`
  (montagem de modelos usada pelo servidor e pelo cliente)
- `assets/` modelos `.rbxm`; `tests/` specs Lune; `tools/` scripts (ex.: simulação de economia); `docs/` decisões
  (ideias para depois em `docs/IDEIAS.md`)
- O cenário do mapa é montado pelo código (ver "Mapa"); o Terrain não é usado.

Cada Service/Controller é um ModuleScript com `Init()` (sem yield) e `Start()`,
executados por `shared/Util/Loader`.

## Regras de desenvolvimento
- Utilize Luau moderno com `--!strict`.
- Prefira ModuleScripts reutilizáveis; evite scripts gigantes.
- Separe lógica de servidor e cliente.
- Nunca confie em informações enviadas pelo cliente: o cliente envia só intenções;
  o servidor valida distância, cooldown, posse e estado, e sorteia todos os resultados.
- Valide transações e recompensas no servidor.
- Balanceamento fica em `shared/Config`, não espalhado no código.
- Lógica pura (sorteios, fórmulas de economia) fica em `shared/Logic` e ganha teste Lune.
- Estado guardado por Instance: tabela comum + `shared/Util/InstanceMemory`, nunca chave fraca
  (`__mode`), que apaga a entrada com o objeto vivo.
- Comente apenas quando necessário.
- Não substitua sistemas existentes sem analisar suas dependências.

## Comandos
- `rojo serve` — sincroniza com o Studio (plugin do Rojo instalado no Studio)
- `wally install` — instala pacotes em `Packages/`
- `selene src` e `stylua --check src` — lint e formatação
- `rojo build -o build/game.rbxl` — verifica se o projeto monta
- `./tools/typecheck.sh` — checagem de tipos (luau-lsp)
- `lune run tests/run.luau` — testes da lógica pura e das Configs

## Terrenos e base
- `PlotService` atribui um dos 8 terrenos (anel de raio `Plots.RingRadius`, perto da borda do mapa)
  quando o perfil carrega e libera na saída.
- `BaseService` monta a base via `server/Base/BaseBuilder` (greybox). A hierarquia
  documentada no topo do BaseBuilder (Door, Chambers/ChamberN, CollectPanel, LabComputer, Spawn)
  é o contrato dos outros sistemas: manter os nomes ao trocar pela arte final.
- Geometria pura em `shared/Logic/BaseLayout` (testada no Lune).

## Mapa
- Plano, etapas e o que já foi testado em `docs/MAPA.md`. Números em `Config/Map`; peças calculadas
  em `Logic/MapLayout` (puro, testado) e montadas por `server/Map/MapBuilder` em `Workspace.Scenery`.
  `MapService` cria o cenário e o céu (a atmosfera só aparece com um `Sky` no Lighting).
- O chão de caça tem ondulações baixas de areia (`Logic/Relief`, `Config/Map.Relief`): quem põe algo
  no chão soma `shared/Util/Ground.Height(x, z)` a `Plots.GroundY`. O terreno das bases é plano.
  Nada do cenário treme, solta partícula ou parece rocha
  de esconderijo. Teto de `Map.MaxParts` peças.
- Nada é círculo perfeito: as bordas das zonas e o paredão são perfis ondulados (`Logic/Shape`:
  raio em função do ângulo). Quem precisa saber o raio de uma zona usa `Shape.Radius(perfil, ângulo)`.
- Morros (`Map.Hills`) e dunas (`Map.Dunes`) ficam fora do chão de caça, ou com círculo sem
  esconderijos (`MapLayout.KeepOuts`). Fora das zonas e dos terrenos.
- A nave cravada ocupa o meio: a Cratera começa em `Zones.Crater.Inner` = `Map.Wreck.KeepOutRadius`.
  A abertura esconde por nome os Models que só existem depois da queda.

## Câmaras e produção
- Alien é dado (`data.Aliens[id]`: espécie, mutação); câmara = `data.Chambers[slot] = id`.
  Aliens sem câmara ficam só em `Aliens` (reserva). Tudo passa por `AlienService`.
- Produção por horário: `data.ChamberCollectedAt[slot]` + `shared/Logic/Production`
  (pura, testada no Lune), com teto de `Economy.ChamberAccumulationCapSeconds`.
  Nunca somar Gosma por tick.
- `ChamberService` mostra o alien (greybox), cuida do Painel de Coleta (ProximityPrompt,
  só o dono recolhe) e do contador "Gosma pronta". `BaseService.Built` povoa a base ao montar.
- Comandos de debug: `/alien`, `/coletar`, `/tempo`.

## Rede (Net)
- Todas as remotes são declaradas em `shared/Net/Definitions` (Direction ToClient/ToServer).
  Remotes ToServer exigem `Validators` (um por argumento) e `MaxPerSecond`.
- Servidor: `server/Net/NetServer` (`Send`, `On`); `On` valida argumentos e limita a
  frequência por jogador antes de chamar o handler. Cliente: `client/Net/NetClient`.
- Validadores e limite de frequência são lógica pura, testados no Lune.

## Caçada
- `HuntService` mantém até `Hunt.MaxSpots` esconderijos nas zonas com `Active = true`
  (`Config/Zones`) e solta aliens (até `Hunt.MaxOutside`), sorteando raridade e espécie
  no servidor via `Logic/RarityRoll` (teto de raridade por zona).
- Nem toda rocha esconde um alien: cada zona mantém `Hunt.OccupiedFraction` das rochas ocupadas
  (`spot.Occupied` / atributo `Occupied`, `Logic/SpotPlacement.OccupiedQuota`). Rocha vazia não
  solta alien, não dá sinal no Detector e recusa isca sem consumi-la. O atributo vai ao cliente
  (o Detector precisa), então um trapaceiro consegue lê-lo.
- `server/Aliens/AlienModel` é o visual provisório do alien (câmara e caçada). O letreiro dele é o
  `Label` (desenho da carta); quem o altera usa o próprio AlienModel (`MarkStolen`).
- Faixas de aviso no desenho da carta: evento em `EventController`; alarmes (roubo, invasão) com
  `Plate.Alarm`.
- Debug: `/esconderijos`, `/ir`, `/sair [Especie]`. Respostas dos comandos vão ao chat do jogador.
- Arpão (`HarpoonService`): cliente manda só `HarpoonFire(direção)` e `PullInput(0..3)`.
  Servidor: mira assistida (`Logic/Aim`), alcance, linha de visão, recarga, reserva do alien
  (`HuntService:Claim`, atômico) e o puxão. Com a mochila cheia o disparo é recusado.
- Puxão = um minigame por comportamento de fuga (`Logic/Minigames`, puro e testado; valores em
  `Config/Minigames`, dificuldade em `Config/Harpoon`; ver `docs/MINIGAMES.md`). Cliente:
  `MinigameController` (cabo, comandos), `client/Minigames/Board` (quadro, selos e resultado, no
  desenho da carta) e `client/Minigames/Views` (cada desafio). Os
  sinais vêm do mundo (alien, cabo vermelho): nada de aviso "solte agora".
- Mochila: `data.Backpack` (ids de `data.Aliens`, fora das câmaras), capacidade por nível em
  `Config/Backpack`. `AlienService` (AddToBackpack, UnloadBackpack) guarda as regras;
  `BackpackService` cuida da mochila nas costas (modelo da aparência) e do Painel de Descarga
  (`UnloadPanel`, laranja, só o dono). `Logic/Backpack` é puro e testado. Contagem replicada nos atributos
  `BackpackCount`/`BackpackCapacity` do Player. Debug: `/mochila`.
- Base cheia: o que não cabe ao descarregar vira a janela `BackpackFullController`
  (`BackpackLeftovers`); `BackpackSell` e `BackpackSwap` (troca pelo alien de câmara que menos
  produz, que é vendido) só valem junto ao próprio `UnloadPanel` (`Backpack.ManageDistance`).
  As bolinhas do tanque seguem a grade de `Backpack.Tank` (`Logic/Backpack.BallOffset`).
- Captura sem erro é "perfeita" e paga `Harpoon.PerfectBonusFraction`; o minigame só vale depois
  de `Minigames.PrepSeconds`. Referências de design em `docs/PESQUISA-MINIGAMES.md`.
- Disparo e recarga em Fusion 0.3 (`client/Controllers/HarpoonController`); cabo em `client/Effects/Cable`.

- Iscas (`BaitService`, `Config/Baits`): cliente manda só `BaitThrow(idDaIsca, direção)`. Servidor
  escolhe o esconderijo (mira assistida, `Hunt.BaitRange`), cobra (Comum grátis a cada 30 s via
  atributo `FreeBaitReadyAt`), confere vaga (`HuntService:CanBait`) e agenda a saída em 2–4 s
  (`HuntService:Bait`). O sorteio usa `RarityRoll.Merge(Baits.BaseMultipliers, multiplicadores)`;
  Secret só sai com a Cósmica. O alien de isca fica reservado a quem a jogou por
  `Hunt.BaitReserveSeconds` (`IsReservedForOther`, respeitado pelo `HarpoonService`).
- Estoque de iscas: `data.BaitStock[baitId]` (v4 do perfil), máx. `Baits.MaxStock`. A loja
  (`BaitBuy(id, qtd)`, botão LOJA/tecla B) compra pelo `BaitService` com `Logic/BaitShop.Plan`
  (puro, testado); jogar a isca consome 1 do estoque (a Comum também é grátis a cada 30 s).
  Estoque replicado nos atributos `BaitStock_<Id>` do Player. A janela (`UI/ShopWindow`) usa o
  desenho da carta, com abas ISCAS e APARELHOS.
- Detector (`DetectorService`, `Config/Detector`, `Logic/Detector`): atributo `DetectorRange` por
  nível; `client/Controllers/DetectorController` treme a rocha ocupada mais próxima (State Hidden)
  e bipa. Quem tem o Radar de Bolso vê o celular no canto da tela (`client/UI/Radar`, geometria
  em `Logic/Detector.RadarPoint`) com ping no lugar do bipe. Controles: G joga a isca, T troca de
  isca, V tira/guarda o radar (vale só na sessão); o bipe liga e desliga nas Configurações (salvo);
  no toque, o radar fica abaixo dos menus, tocar nele guarda e o botão pequeno que sobra tira de
  novo.
- Aparelhos da loja (`Config/Gadgets`, `GadgetService`): compra única em Gosma
  (`GadgetBuy(id)`), gravada em `data.Gadgets[id]` e replicada no atributo `Gadget_<Id>`. Hoje só o
  Radar. A janela da loja (`ShopHud`, no `BaitController`) lista iscas e aparelhos.

## Fuga dos aliens
- `Logic/Flee` (puro, testado) dá a posição do alien em função de comportamento, semente e
  tempo (`Workspace:GetServerTimeNow()`); parâmetros em `Config/Flee`.
- O servidor não move a peça: guarda `spot.Motion` e usa `HuntService:GetAlienPosition(spot)`.
  Quem precisar da posição de um alien solto no servidor usa isso, nunca `alien.Position`.
  O cliente anima com os mesmos atributos (`AlienMotionController`).
- Arpoado, o alien para (o Flutuante sobe). O alien nunca sai do anel da zona dele.
- Dorminhoco volta a se enterrar em 6 s; Brutamontes derruba quem continua puxando no tranco
  (`KnockedDown`).

## Corpos e animações dos aliens
- Detalhes em `docs/ALIENS.md`. 8 famílias (`Species.Rig`; o GDD previa 3, mudança do usuário).
- `Logic/AlienRig` (peças por espécie) e `Logic/AlienAnimation` são puros e testados;
  `server/Aliens/AlienRigBuilder` monta com `Motor6D` na peça `Alien` (o corpo continua sendo ela);
  `AlienAnimationController` anima no cliente, só perto da câmera, sem mudar tamanho de peça.
- Espécie em `Config/AlienMeshes` (hoje o Zorp) usa malha feita no Blender (`tools/blender`),
  baixada por `server/Aliens/AlienMeshTemplates`; o corpo por peças é a reserva.
- Aparição própria por espécie em `client/Effects/Appearances` (`AppearanceController`,
  `State/AlienAct`; só visual). Cartinha em `Config/AlienCards` + `client/UI/AlienCard`, mostrada
  na primeira captura (`AlienCardController`).
- O visual das mutações vale igual para todos os aliens (`MutationLooks`). Cenas de encontro,
  captura e fuga são do cliente e respeitam a configuração "Cenas animadas".
- Peça presa por `Motor6D` segue o corpo sozinha; só os enfeites ancorados de mutação (atributo
  `Local`) precisam ser movidos. Peça com atributo `Shade` é repintada por `Visual/AlienPaint`.

## Zonas e credenciais (5c)
- `Config/Zones`: anéis de contorno irregular (perfis `Inner`/`Outer`): Cratera no meio, Cânion em
  volta, Deserto até a borda, onde ficam as bases. `Spots` é a cota de esconderijos de cada zona
  (soma = `Hunt.MaxSpots`).
- Zona com `CredentialCost` é cercada: `ZoneService` vende (`CredentialBuy(zoneId)`, regras em
  `Logic/ZoneAccess`, `Requires` = compra em ordem), grava em `data.Credentials` e replica nos
  atributos `Credential_<ZoneId>`.
- A cerca (`Workspace.ZoneFences/<ZoneId>`, Model Persistent, `Logic/FenceLayout`) é sólida, com 4
  portões (`Zones.GateDegrees`) por onde qualquer um passa. Sem a credencial, quem entra dispara o
  alarme e é fuzilado por soldados invencíveis (`GuardService`, `Config/Intrusion`,
  `Logic/Intrusion`; soldados e avisos no `GuardController`). É decisão do usuário que muda o GDD,
  onde a cerca barra. Cerca aberta por evento (atributo `Open`) não dispara alarme. O muro
  (`server/Map/FenceBuilder`) barra o disparo do Arpão; os portões não. Arpão e iscas continuam recusando
  esconderijos de zona bloqueada (`ZoneService:CanHunt`).
- Os fios do alto do muro matam quem encosta (`Config/Intrusion.Wire`, `Logic/Intrusion.TouchesWire`,
  no `GuardService`).
- Gestos dos mercadores e soldados (só visual): `Config/NpcMoves`, `Logic/NpcMoves`,
  `MerchantAnimationController` (atributo `DealAt` na barraca) e `GuardController`. O mercador anda
  pela loja numa rotina pela hora do servidor (`Config/ShopRoutines`, `Logic/ShopRoutine`; o teste
  não deixa o caminho atravessar móvel), com objetos de `client/Effects/ShopProps`; as peças móveis
  da loja são animadas por `client/Effects/ShopFx`.
- Todo NPC é um personagem R15 do Roblox com roupa pronta do catálogo (`server/Npc/CatalogNpc`;
  soldados em `server/Guards/SoldierTemplate` e `client/Guards/Soldier`). Nunca trazer scripts de
  itens de terceiros.
- Cliente: `client/State/Credentials` (visual) filtra Detector e mira; a compra fica na tela
  do Laboratório.
- Os comandos `/ir` e `/sair` só usam esconderijos de zonas liberadas para quem digitou.

## Mercadores
- Detalhes e roteiro de teste em `docs/MERCADORES.md`. Números em `Config/Merchants`, regras puras
  em `Logic/Merchants`.
- `MerchantService`: dois fixos (Zé Sucata compra da mochila; Dona Cometa vende iscas) e os
  especiais que se revezam (atributos `MerchantSpecial`, `MerchantSpecialEndsAt` no Workspace).
  A Dona Cometa tem estoque por jogador que volta a cada 30 min (`Restock`, `Merchants.Cycle`,
  `data.Restock`).
  Cada um tem uma loja própria (peças em `Logic/ShopLayout`, prévia por `tools/blender/lojas`),
  montada por `server/Merchants/StallBuilder` (roupa em `Look`); janela no `MerchantController`.
- O cliente só pede `MerchantSell(mercador, alien)` ou `MerchantBuy(mercador, isca, qtd)`; o servidor
  confere distância, o que o mercador aceita, cota da visita e preço. Debug:
  `/mercador [colecionador|cosmico|fim]`.

## Aparência (ferramenta, mochila e relógio)
- Detalhes e roteiro de teste em `docs/APARENCIA.md`. Opções em `Config/Loadout`, modelos como listas
  de peças em `Logic/GearLayout` (puro, testado), montados por `shared/Visual/Gear`.
- É só visual: Arpão, Aspirador e Raio Trator têm o mesmo alcance e puxão; as mochilas, a mesma
  capacidade. No código o sistema de captura continua se chamando Arpão (`Harpoon`).
- `data.Loadout` salvo no perfil; `LoadoutSet` validado no `LoadoutService`, que replica `GearTool`,
  `GearToolColor`, `GearPack`, `GearPackColor`, `GearWatch`, `GearWatchColor`, `GearChosen` e põe a
  ferramenta na mão. O relógio no pulso é do `WatchService` (modelos em `Logic/WatchLayout`, montados
  por `Gear.Watch`); a cor dele pinta o holograma (`Watch.Accent`, `Gear.WatchGlow`). Quem ocupa a
  mão usa `LoadoutService:Stow`.
- Tela em `WardrobeController` (prévia em `client/UI/GearPreview`): obrigatória no primeiro JOGAR,
  depois pelo botão APARÊNCIA do menu e pela camiseta no topo do Laboratório (no computador da base).
- Toda ferramenta nova mantém o aviso de tranco: o cabo (`client/Effects/Cable`, estilo em
  `Config/Loadout`) fica vermelho e treme, e nenhum estilo usa vermelho fora disso.

## Correr e animações do caçador
- Detalhes e roteiro de teste em `docs/ANIMACOES.md`. Números em `Config/Movement` e
  `Config/HunterMoves`.
- `MovementService` é o único que mexe em `WalkSpeed` e pulo (regras em `Logic/Movement`, puro);
  quem muda o estado chama `MovementService:Refresh`. O cliente manda só `Sprint(ligado)`; fôlego
  nos atributos `Stamina` e `Running`. Carregando alien roubado, puxando ou atordoado não corre.
  `SprintController`: Shift (o Shift Lock do Roblox fica desligado) ou botão no toque.
- Parado, andar e correr: `Logic/HunterMoves` (puro, testado; mesmas fórmulas de
  `tools/blender/cacador.py`), aplicado nas juntas R15 pelo `HunterAnimationController`. Quem põe
  pose em personagem usa `client/Effects/PoseLayers` (camadas em ordem fixa; o relógio por cima).
  Prioridade de animação se compara por item (`Core` vale 1000, acima de `Action`).
- Ferramenta: o `HarpoonService` replica `HuntAct`/`HuntActAt`; as poses são de `HunterMoves.Act`.
  O tranco vem de `State/PullState.IsJerking`; no puxão o `MinigameController` vira o caçador para
  o alien.
- Pegadas: `client/Effects/Footsteps` (sons em `Config/Footsteps`), no ritmo do ciclo, no lugar do
  `Running` do Roblox. Rastro na areia e areia subindo na corrida em `client/Effects/SandTracks`.
  Medidor de fôlego em `client/UI/StaminaMeter`.
- Efeitos de ação (só visual; `Config/ActionFx`, `Logic/ActionFx`): peças em
  `client/Effects/Burst`, disparo em `Effects/Shot`, ligados pelo `ActionFxController` aos
  atributos `HuntAct`/`HuntActAt`/`HuntAim`. O ganho de Gosma é do `GosmaHudController`.

## Teleporte
- Botões na tela (`TravelController`; `Config/Travel`): base e mercadores fixos. O cliente manda só
  `Travel(destino)`; o `TravelService` recusa quem carrega um alien roubado, puxa ou está atordoado
  (`Logic/Travel`, testado), aplica a recarga e move o personagem. No toque ficam numa linha abaixo
  dos menus (`TouchLayout.Travel`), com o radar abaixo deles (`TouchLayout.RadarTop`).

## Economia (Etapa 5)
- Venda: `AlienService:Sell` paga `Logic/Upgrades.SellValue` (valor base = Gosma/s × `ValueSeconds`
  da raridade; `Economy.SellFraction`). Na base, ProximityPrompt "Vender" (segurar 1,5 s, tecla X,
  só o dono) no alien da câmara (`ChamberService`).
- Upgrades de equipamento: `Config/Upgrades` (custos por nível, tabela do GDD seção 9; a ordem
  Arpão/Detector/Mochila foi inferida do texto do PDF), `UpgradeService` (`UpgradeBuy(id)`),
  níveis replicados em `Upgrade_<Id>`; o efeito de cada nível fica em `Harpoon.PowerByLevel`,
  `Detector.RangeByLevel` e `Backpack.CapacityByLevel` (teste confere que os níveis batem).
- Nível da base (5b): `BaseUpgrade` (sem argumentos) → `Logic/BaseProgress.Next` (só níveis
  `InMVP`, hoje até o 3), cobra `BaseLevels.Cost`, sobe `data.BaseLevel` e chama
  `BaseService:Rebuild` (refaz a base no mesmo terreno; `Built` repovoa câmaras e painéis e o
  dono volta ao Spawn). O nível vai ao cliente no atributo `BaseLevel`.
- Tela do Laboratório: aberta no computador da base (`LabService`, prompt "Usar", remote `LabOpen`;
  `Config/Lab`). Toda compra dela passa por `LabService:Require` (junto ao próprio computador).
  `LabController`: janela no desenho da carta
  (`UI/Plate.Window`) com figura 3D e nível em pontinhos por item; no topo, a camiseta abre a
  Aparência.

## Câmara de Mutação (Etapa 6)
- `MutationService`: prompt "Mutar" no console da máquina (só o dono) → `MutationOffers`; o cliente
  manda só `MutationStart(alienId)`. O servidor confere dono, distância e Gosma, sorteia na hora do
  pagamento (`Logic/Mutation`, puro; chances em `Config/Mutations`) e já salva.
- Durante `MutationChamber.DurationSeconds` o alien fica no tubo: `AlienService:IsBusy` (em memória)
  impede venda e troca, e ele não produz. O roubo (Etapa 7) precisa respeitar isso.
- Visual por mutação em `server/Aliens/MutationLooks`; o cliente anima a máquina (atributo
  `BusyUntil`) e Glitch/Cósmico (marca `MutationFx`) em `MutationFxController`.
- Roleta no tubo: o servidor troca o visual do `TubeAlien` e o letreiro seguindo o roteiro de
  `Logic/Mutation.Reel` (puro, testado; tempos em `MutationChamber.Reel`), que desacelera e para
  no resultado `HoldSeconds` antes do fim.
- Janelas de lista abertas por um console do mundo usam `client/UI/PlateList`. Detalhes em `docs/MUTACAO.md`. Debug:
  `/mutacoes [n]`.
- Toda janela fica dentro de um `client/UI/Modal` (véu, acima do HUD, uma por vez). O desenho
  novo é o da carta (`client/UI/Plate`: placa azul-escura, aba do nome, molduras, dica do BIP),
  usado pelo menu, Laboratório, Aparência, LOJA, mercadores, mutação, base cheia, ganhos offline e
  tela inicial. De `client/UI/Window` vêm as peças de dentro delas (`Window.Action`, `Window.Price`,
  `Window.List`, `Window.Confirmed`).
  Refino da HUD em `docs/HUD.md`.

## Roubo e defesa (Etapa 7)
- Detalhes, decisões e roteiro de teste em `docs/ROUBO.md`. Números em `Config/Security`.
- Regras puras: `Logic/Steal` (quem pode roubar), `Logic/DoorLock`, `Logic/Seals`, `Logic/Laser`.
- Durante o roubo o alien continua nos dados do dono; a posse só muda em
  `AlienService:CompleteTheft` (câmara livre do ladrão). Quem mexe em alien de câmara usa
  `AlienService:IsAvailable` (nem em experimento, nem sendo roubado); a produção de um alien
  levado para no `ProductionClock`.
- `StealService`: prompt "Roubar" (via `ChamberService.AlienShown`), carregar, lasers,
  fiscalização e Bastão (`BatonSwing`, sem argumentos). `SecurityService`: Trava (`LockPanel`),
  escudo pós-roubo, novato e expulsão. `FriendService`: amizades (debug `/amigo`).
- Atributos no Player: `CarryingFrom`, `CarrySpecies`, `CarryMutation`, `CarryUntil`,
  `CarryDefenders`, `StunnedUntil`, `FreeChambers`, `NoviceRemaining`; na base, `Alarm`.
  Quem carrega ou está atordoado não usa Arpão nem iscas.
- Perfil v5: `RobbedBy` (limite por vítima), `ShieldUntil`, upgrades `DoorLock` e `SealedChamber`.
- ProximityPrompt novo recebe a marca `OwnerPrompt` ou `VisitorPrompt` (o `SecurityController`
  decide quem vê). A porta trancada e os lasers são visuais no cliente; o servidor expulsa
  intrusos e derruba o alien.
- Debug: `/novato`, `/nivel`, `/amigo`, `/roubo`, `/limpardefesa`.

## Eventos de servidor (Etapa 8)
- Detalhes, decisões e roteiro de teste em `docs/EVENTOS.md`. Números em `Config/Events`.
- Agenda pura em `Logic/EventSchedule` (um por vez, 10–12 min, aviso de 15 s); `EventService` a
  segue, liga `server/Events/<Id>` (Start/Step/Stop) e replica `EventId`, `EventPhase` e
  `EventEndsAt` no Workspace. O cliente (`EventController`) só desenha.
- Chuva de OVNIs: cápsulas são esconderijos sem rocha (`HuntService:DropCapsule`, `spot.Capsule` /
  atributo `Capsule`), fora dos limites do mapa, e qualquer um pode arpoar. `ZoneService:SetOpen`
  derruba as cercas (atributo `Open`) sem liberar as rochas das zonas.
- Tempestade Radioativa: um raio por alien (solto ou de câmara), 15% de mutação que nunca piora.
  `AlienService:GrantMutation` (câmara) e `HuntService:MutateAlien` (solto, `spot.Mutation`).
- Enfeites de mutação são peças ancoradas com o atributo `Local`; quem mover o corpo as move.
- Debug: `/evento [ovnis|tempestade] [ja]`, `/evento fim`.

## Primeira experiência (Etapa 9)
- Detalhes, decisões e roteiro de teste em `docs/PRIMEIRA-EXPERIENCIA.md`.
- Tutorial: regras em `Logic/Tutorial`, textos e números em `Config/Tutorial`, `TutorialService`
  (atributo `TutorialStep`) e `TutorialController` (seta por `Logic/Guide`, balão, confetes).
  Perfil v6: `data.Tutorial`.
- Montinho do novato é um esconderijo particular (`HuntService:CreatePrivate`, `spot.Owner`,
  atributo `Owner`). Código novo que escolhe esconderijos usa `HuntService:CanUse`.
- Câmara de Mutação fechada nos 5 primeiros minutos do novato; a primeira é grátis (Radioativo).
- Ganhos offline: `OfflineService` + `Logic/Offline` (50%, teto 4 h); janela no `OfflineController`.
- Catálogo: `data.Catalog`, `Logic/Catalog`, atributos `Catalog_<Especie>`, `CatalogController`
  (aba do menu do relógio, tecla K). Todo jeito novo de ganhar alien passa pelo `AlienService`, que
  registra.
- Aviso que o novato precisa ver vai como `Toast` (tela); `Notice` só aparece no chat.
- Debug: `/tutorial [reiniciar|pular|mutacao]`, `/fora <minutos>`.

## Menu, abertura e configurações
- Detalhes, história ("A Queda da Nave-Mãe", guia BIP) e roteiro de teste em `docs/HISTORIA.md`.
- `MenuController` (uma vez por sessão) e `client/Intro` (Cutscene, Props, Takeover, Curtain).
  Roteiro em `Config/Intro` + `Logic/Intro`. Na primeira vez (`data.IntroSeen`), JOGAR passa pela
  abertura.
- Logo (`client/UI/Logo`, na tela inicial e no fim da abertura): imagem 2:1 de `Config/Intro.Logo`
  (arte em `assets/logo`), balançando na frente de luzes verdes (paradas com menos movimento); sem o
  id, o nome numa placa. Na tela inicial só a logo muda de altura:
  o resto da coluna tem medidas fixas e cabe num celular deitado.
- Enquanto `State/Intro.IsActive()`, o jogo está escondido. Interface que precisa aparecer por
  cima do menu leva o atributo `Takeover.Attribute`; quem redesenha a cada quadro confere o estado.
- Proteção contra roubo no menu: `IntroService:GetMenuProtection` (acaba no `IntroFinished` ou em
  60 s), regra `VictimInMenu` em `Logic/Steal`.
- Configurações (`SettingsController`, aba do menu / tecla P; na tela inicial, janela própria):
  som, volume, música da captura, sons de efeitos, bipe do Detector e cenas animadas
  (`Audio.Add(som, "Capture" | "Effects")`; músicas em `Config/CaptureMusic`, `/somcaptura`), em `data.Settings`, com `SettingsSet` validado no `SettingsService` e `State/Settings` no cliente.
  Todo som novo entra no grupo do jogo com `State/Audio.Add`.

## Relógio holográfico
- Detalhes em `docs/RELOGIO.md`. O menu do jogo é o relógio (botão RELÓGIO no toque, MENU / tecla M
  no teclado), com as abas Catálogo, Configurações e Controles em `client/UI/Watch` (`Watch.Add`).
  Laboratório, Aparência, LOJA, mercadores e consoles do mundo continuam janelas. Ideia de
  computador de pulso, com desenho próprio (nada de arte ou layout de outro jogo).
- No fim do tutorial o BIP sai do relógio (`Effects/WatchBip`, quando fala) e convida a abri-lo.
- `WatchController` cuida de pose (`Effects/WatchPose`), câmera, feixe e fechamento;
  `WatchService` põe o relógio no pulso, no modelo e na cor escolhidos, e o atributo `WatchOpen`
  (só visual).
- Figuras 3D: `PortraitService` monta `ReplicatedStorage.Portraits`; o cliente usa `UI/Portrait`.
  Cartas: `Config/AlienCards` (todas as espécies), `UI/AlienCard` e `UI/CardReveal`.

## HUD
- Refino em `docs/HUD.md`. Peças da HUD usam o tema: `client/UI/Theme` (cores, textos, cantos,
  traços), `Kit` (placa, texto, botão que afunda) e `Icons` (desenhos feitos de retângulos, no lugar
  de emoji ou símbolo). `Widgets` (visual antigo) ficou só na legenda da abertura e no balão do tutorial.
- Layout: Gosma no topo à direita (`GosmaHudController`: total animado, Gosma/s, o que está pronto
  e gotas voando a cada ganho), Mochila em espaços logo abaixo, botões de caça no canto inferior
  direito.
- O servidor replica nos atributos do Player: `Gosma` (CurrencyService), `GosmaPerSecond` e
  `GosmaPending` (ChamberService, 1x/s). O HUD só lê atributos; nunca calcula economia.
- Botões de ação e de menus só aparecem fora do teclado e mouse (`client/State/InputMode`,
  por `UserInputService.PreferredInput`). No teclado há o quadro da isca, a dica do minigame, o
  botão MENU (M) e a lista de controles na aba Controles do menu (`ControlsController`, tecla H).
  Atalho novo entra também nessa lista.
- No toque o meio da tela fica livre: Arpão (ou Bastão, com um ladrão perto), Isca, troca de isca
  e os botões do minigame se agrupam em volta do pulo do Roblox (`Logic/TouchLayout`, testado no
  Lune; `client/State/TouchSlots`); LOJA e RELÓGIO ficam numa linha no alto à esquerda
  (`client/UI/MenuBar`), o radar abaixo dela (sem descer até o analógico), faixas de aviso no centro
  do alto com `TouchLayout.TopReserve`, e a barra do puxão vai para o topo.
- Preferências do jogador (`client/State/Accessibility`): movimento novo na interface, na câmera ou
  clarão de tela consulta `ReducedMotion()`; fundo translúcido atrás de texto usa `Backing`. O
  "Tamanho do texto" ganha teto em `TextSizeController` (`Theme.TextRoom`, atributo `TextRoom` para
  outra folga). Debug no Studio, pelo cliente: atributos `DebugReducedMotion` e
  `DebugTransparency`.

## Dados salvos
- ProfileStore oficial copiado em `src/server/Vendor/` (não editar; fora do lint).
- Formato em `shared/Types.luau`; perfil inicial em `DataService/Template.luau`;
  mudanças de formato exigem passo em `DataService/Migrations.luau` (campo novo com valor
  padrão não precisa: o `Reconcile` preenche).
- Gosma só muda via `CurrencyService` (Add/TrySpend).
- Comandos de debug no chat (Studio): `/gosma <n>`, `/dados`, `/resetdados`.

## Processo de trabalho
1. Analise a estrutura antes de modificar.
2. Planeje a implementação.
3. Desenvolva em pequenas etapas (seguir a ordem da seção 16 do GDD).
4. Verifique erros e dependências (lint, formatação, build).
5. Documente alterações importantes.
6. Nunca publique alterações sem minha autorização.

## Identidade do jogo
- Tema: "cientista maluco + Área 51", ficção científica de desenho animado.
- Ambiente: laboratório secreto (bunker por trás de fachada discreta) e deserto de caçada.
- Visual: low-poly colorido e exagerado, SmoothPlastic + Neon, céu sempre claro.
- Progressão: caçar, experimentar, evoluir o laboratório e roubar/defender.
- Não copiar arte, nomes, HUD ou layout de Steal a Brainrot nem de Zombie Catchers.
