--!strict
-- Aliens como dados: cada alien tem id, espécie e mutação, guardados no perfil do dono.
-- Aliens fora de câmara ficam apenas em data.Aliens (reserva). Só o servidor cria e move aliens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local BackpackLogic = require(ReplicatedStorage.Shared.Logic.Backpack)
local CatalogLogic = require(ReplicatedStorage.Shared.Logic.Catalog)
local Merchants = require(ReplicatedStorage.Shared.Logic.Merchants)
local MutationLogic = require(ReplicatedStorage.Shared.Logic.Mutation)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Production = require(ReplicatedStorage.Shared.Logic.Production)
local Seals = require(ReplicatedStorage.Shared.Logic.Seals)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

-- Roubo em andamento. O alien continua nos dados do dono (a posse só passa quando o ladrão o
-- coloca numa câmara própria); aqui fica quem o está levando. Só em memória: quem sai, sai com
-- tudo o que é seu.
export type Theft = {
	Owner: Player,
	Thief: Player,
	AlienId: string,
	-- os.time() em que saiu da câmara: dali em diante não produz.
	Since: number,
}

-- Espera a faixa da captura (ou da mutação) sair da tela, que fica no mesmo lugar do aviso.
local CATALOG_TOAST_DELAY = 3

local AlienService = {
	-- Disparado quando o conteúdo de uma câmara muda (slot, alienId ou nil se esvaziou).
	ChamberChanged = Signal.new() :: Signal.Signal<Player, number, string?>,
	-- Disparado quando a Mochila de Contenção muda.
	BackpackChanged = Signal.new() :: Signal.Signal<Player>,
}

-- Aliens dentro da Câmara de Mutação: não produzem e não podem ser vendidos (nem roubados).
-- Só em memória: o resultado já está salvo quando o experimento começa.
local busy: { [Player]: { [string]: boolean } } = {}
-- Indexado pelo ladrão: cada um carrega no máximo um alien.
local thefts: { [Player]: Theft } = {}

-- Replica ao dono a contagem da mochila (atributos do Player, somente leitura no cliente).
local function syncBackpack(player: Player, data: Types.PlayerData)
	player:SetAttribute("BackpackCount", #data.Backpack)
	player:SetAttribute(
		"BackpackCapacity",
		BackpackLogic.Capacity(BackpackConfig.CapacityByLevel, data.Upgrades.Backpack)
	)
end

-- Colunas do Catálogo: o estado normal e as mutações, na ordem.
local catalogStates: { string } = { Mutations.NormalKey }
for _, mutation in Mutations.List do
	table.insert(catalogStates, mutation.Id)
end

-- Replica ao dono um número por espécie, com um bit por estado descoberto.
local function syncCatalog(player: Player, data: Types.PlayerData, speciesId: string)
	player:SetAttribute(`Catalog_{speciesId}`, CatalogLogic.Mask(data.Catalog[speciesId], catalogStates))
end

-- Anota no Catálogo e, se for novidade, avisa o dono.
local function discover(player: Player, data: Types.PlayerData, speciesId: string, mutationId: string?)
	if not CatalogLogic.Register(data.Catalog, speciesId, mutationId or Mutations.NormalKey) then
		return
	end
	syncCatalog(player, data, speciesId)
	local name = Species.ById[speciesId].DisplayName
	local mutation = if mutationId then Mutations.ById[mutationId] else nil
	if mutation then
		name ..= ` {mutation.DisplayName}`
	end
	task.delay(CATALOG_TOAST_DELAY, function()
		if player.Parent then
			NetServer.Send(player, "Toast", `Novo no Catálogo: {name}!`, "good")
		end
	end)
end

-- Perfis antigos (ou quem saiu no meio de um experimento): tudo o que o jogador tem entra.
local function loadCatalog(player: Player, data: Types.PlayerData)
	for _, record in data.Aliens do
		CatalogLogic.Register(data.Catalog, record.Species, record.Mutation or Mutations.NormalKey)
	end
	for _, species in Species.List do
		syncCatalog(player, data, species.Id)
	end
end

function AlienService:Init()
	DataService.ProfileLoaded:Connect(syncBackpack)
	DataService.ProfileLoaded:Connect(loadCatalog)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

function AlienService:GetBackpack(player: Player): { string }
	local data = DataService:GetData(player)
	return if data then table.clone(data.Backpack) else {}
end

function AlienService:GetBackpackCapacity(player: Player): number
	local data = DataService:GetData(player)
	return if data then BackpackLogic.Capacity(BackpackConfig.CapacityByLevel, data.Upgrades.Backpack) else 0
end

function AlienService:IsBackpackFull(player: Player): boolean
	local data = DataService:GetData(player)
	return data == nil or #data.Backpack >= AlienService:GetBackpackCapacity(player)
end

-- Guarda um alien (já existente em data.Aliens, fora de câmara) na mochila.
function AlienService:AddToBackpack(player: Player, alienId: string): boolean
	local data = DataService:GetData(player)
	if not data or data.Aliens[alienId] == nil or AlienService:IsBackpackFull(player) then
		return false
	end
	if table.find(data.Backpack, alienId) then
		return false
	end
	for _, placed in data.Chambers do
		if placed == alienId then
			return false
		end
	end
	table.insert(data.Backpack, alienId)
	syncBackpack(player, data)
	AlienService.BackpackChanged:Fire(player)
	return true
end

-- Descarrega a mochila nas câmaras livres. Devolve (colocados, que ficaram na mochila).
function AlienService:UnloadBackpack(player: Player): (number, number)
	local data = DataService:GetData(player)
	if not data then
		return 0, 0
	end

	local freeSlots: { number } = {}
	for slot = 1, AlienService:GetChamberCount(player) do
		if data.Chambers[tostring(slot)] == nil then
			table.insert(freeSlots, slot)
		end
	end

	-- Quem carrega um roubado precisa continuar com uma câmara livre.
	if thefts[player] then
		table.remove(freeSlots)
	end

	local placements = BackpackLogic.PlanUnload(data.Backpack, freeSlots)
	local placed = 0
	for _, placement in placements do
		if AlienService:PlaceInChamber(player, placement.AlienId, placement.Slot) then
			table.remove(data.Backpack, table.find(data.Backpack, placement.AlienId))
			placed += 1
		end
	end
	syncBackpack(player, data)
	AlienService.BackpackChanged:Fire(player)
	return placed, #data.Backpack
end

-- Base cheia: vende o alien da câmara e põe no lugar dele o da mochila. Devolve o valor pago,
-- ou nil se os dois ids não são, respectivamente, da mochila e de uma câmara deste jogador.
function AlienService:SwapWithChamber(
	player: Player,
	backpackAlienId: string,
	chamberAlienId: string
): number?
	local data = DataService:GetData(player)
	if not data or not table.find(data.Backpack, backpackAlienId) then
		return nil
	end
	local slot = AlienService:GetChamberAlienIdOf(player, chamberAlienId)
	if not slot then
		return nil
	end
	local value = AlienService:Sell(player, chamberAlienId)
	if value and AlienService:PlaceInChamber(player, backpackAlienId, slot) then
		table.remove(data.Backpack, table.find(data.Backpack, backpackAlienId))
		syncBackpack(player, data)
		AlienService.BackpackChanged:Fire(player)
	end
	return value
end

-- Atualiza os atributos da mochila (ex.: depois de melhorar a capacidade).
function AlienService:SyncBackpack(player: Player)
	local data = DataService:GetData(player)
	if data then
		syncBackpack(player, data)
		AlienService.BackpackChanged:Fire(player)
	end
end

-- Gosma por segundo do alien numa câmara, com a mutação.
function AlienService:GetGosmaPerSecond(record: Types.AlienRecord): number
	local species = Species.ById[record.Species]
	local mutation = if record.Mutation then Mutations.ById[record.Mutation] else nil
	return Production.GosmaPerSecond(species.GosmaPerSecond, if mutation then mutation.Multiplier else nil)
end

-- Quanto o alien rende se vendido agora (Gosma).
function AlienService:GetSellValue(record: Types.AlienRecord): number
	local species = Species.ById[record.Species]
	local gps = AlienService:GetGosmaPerSecond(record)
	local base = UpgradeLogic.BaseValue(gps, Rarities.ById[species.Rarity].ValueSeconds)
	return UpgradeLogic.SellValue(base, Economy.SellFraction)
end

function AlienService:IsBusy(player: Player, alienId: string): boolean
	local own = busy[player]
	return own ~= nil and own[alienId] == true
end

-- Pode ser vendido, trocado ou mutado, e está produzindo na câmara?
function AlienService:IsAvailable(player: Player, alienId: string): boolean
	return not AlienService:IsBusy(player, alienId) and not AlienService:IsBeingStolen(player, alienId)
end

function AlienService:GetTheft(thief: Player): Theft?
	return thefts[thief]
end

function AlienService:IsCarrying(thief: Player): boolean
	return thefts[thief] ~= nil
end

local function theftOf(owner: Player, alienId: string): Theft?
	for _, theft in thefts do
		if theft.Owner == owner and theft.AlienId == alienId then
			return theft
		end
	end
	return nil
end

function AlienService:IsBeingStolen(owner: Player, alienId: string): boolean
	return theftOf(owner, alienId) ~= nil
end

-- Até que instante a câmara deste alien produziu: agora, ou o momento em que o levaram.
function AlienService:ProductionClock(owner: Player, alienId: string, now: number): number
	local theft = theftOf(owner, alienId)
	return if theft then theft.Since else now
end

-- Soma do valor base de todos os aliens do jogador (anti-predador).
function AlienService:GetTotalBaseValue(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local total = 0
	for _, record in data.Aliens do
		local rarity = Rarities.ById[Species.ById[record.Species].Rarity]
		total += UpgradeLogic.BaseValue(AlienService:GetGosmaPerSecond(record), rarity.ValueSeconds)
	end
	return total
end

function AlienService:CountFreeChambers(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local free = 0
	for slot = 1, AlienService:GetChamberCount(player) do
		if data.Chambers[tostring(slot)] == nil then
			free += 1
		end
	end
	return free
end

-- Tira o alien da câmara do dono para as costas do ladrão. Quem pode roubar quem é regra do
-- StealService; aqui só se garante que os dados permitem.
function AlienService:BeginTheft(owner: Player, alienId: string, thief: Player): boolean
	local slot = AlienService:GetChamberAlienIdOf(owner, alienId)
	if not slot or owner == thief or thefts[thief] or not AlienService:IsAvailable(owner, alienId) then
		return false
	end
	if AlienService:CountFreeChambers(thief) < 1 then
		return false
	end
	thefts[thief] = { Owner = owner, Thief = thief, AlienId = alienId, Since = os.time() }
	AlienService.ChamberChanged:Fire(owner, slot, alienId)
	return true
end

-- O alien volta para a câmara de origem. O tempo fora não conta na produção.
function AlienService:CancelTheft(thief: Player)
	local theft = thefts[thief]
	if not theft then
		return
	end
	thefts[thief] = nil
	local data = DataService:GetData(theft.Owner)
	local slot = AlienService:GetChamberAlienIdOf(theft.Owner, theft.AlienId)
	if not data or not slot then
		return
	end
	local key = tostring(slot)
	local now = os.time()
	local collectedAt = data.ChamberCollectedAt[key] or theft.Since
	data.ChamberCollectedAt[key] = math.min(now, collectedAt + now - theft.Since)
	AlienService.ChamberChanged:Fire(theft.Owner, slot, theft.AlienId)
end

-- Transferência de posse: o alien sai dos dados do dono e entra na câmara livre do ladrão, com a
-- mutação. O dono recebe a Gosma que o alien já tinha produzido. Sem yield: ou acontece tudo, ou
-- nada. Devolve o registro que passou para o ladrão.
function AlienService:CompleteTheft(thief: Player, slot: number): Types.AlienRecord?
	local theft = thefts[thief]
	if not theft then
		return nil
	end
	local owner = theft.Owner
	local ownerData = DataService:GetData(owner)
	local thiefData = DataService:GetData(thief)
	local ownerSlot = AlienService:GetChamberAlienIdOf(owner, theft.AlienId)
	if not ownerData or not thiefData or not ownerSlot then
		return nil
	end
	local record = ownerData.Aliens[theft.AlienId]
	local key = tostring(slot)
	if
		not record
		or slot ~= math.floor(slot)
		or slot < 1
		or slot > AlienService:GetChamberCount(thief)
		or thiefData.Chambers[key] ~= nil
	then
		return nil
	end

	local ownerKey = tostring(ownerSlot)
	local pending = Production.Accrued(
		AlienService:GetGosmaPerSecond(record),
		ownerData.ChamberCollectedAt[ownerKey] or theft.Since,
		theft.Since,
		Economy.ChamberAccumulationCapSeconds
	)
	ownerData.Aliens[theft.AlienId] = nil
	ownerData.Sealed[theft.AlienId] = nil
	ownerData.Chambers[ownerKey] = nil
	ownerData.ChamberCollectedAt[ownerKey] = nil

	local id = tostring(thiefData.NextAlienId)
	thiefData.NextAlienId += 1
	local moved: Types.AlienRecord = {
		Species = record.Species,
		Mutation = record.Mutation,
		CapturedAt = record.CapturedAt,
	}
	thiefData.Aliens[id] = moved
	thiefData.Chambers[key] = id
	thiefData.ChamberCollectedAt[key] = os.time()
	thiefData.Stats.Steals += 1
	thefts[thief] = nil
	discover(thief, thiefData, moved.Species, moved.Mutation)

	if pending > 0 then
		CurrencyService:Add(owner, pending)
	end
	AlienService.ChamberChanged:Fire(owner, ownerSlot, nil)
	AlienService.ChamberChanged:Fire(thief, slot, id)
	return moved
end

function AlienService:IsSealed(player: Player, alienId: string): boolean
	local data = DataService:GetData(player)
	return data ~= nil and data.Sealed[alienId] == true
end

function AlienService:GetSealSlots(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	local slots = Security.Seal.SlotsByLevel
	return slots[math.clamp(data.Upgrades.SealedChamber, 1, #slots)]
end

-- Sela ou tira o selo de um alien de câmara. nil se o alien não está disponível.
function AlienService:ToggleSeal(player: Player, alienId: string): Seals.Result?
	local data = DataService:GetData(player)
	if
		not data
		or not AlienService:GetChamberAlienIdOf(player, alienId)
		or not AlienService:IsAvailable(player, alienId)
	then
		return nil
	end
	local before = table.clone(data.Sealed)
	local result: Seals.Result = Seals.Toggle(data.Sealed, alienId, AlienService:GetSealSlots(player))
	for slotKey, placed in data.Chambers do
		local slot = tonumber(slotKey)
		if slot and before[placed] ~= data.Sealed[placed] then
			AlienService.ChamberChanged:Fire(player, slot, placed)
		end
	end
	return result
end

-- Preço de mutar este alien (Gosma). Não depende da mutação que ele já tem.
function AlienService:GetMutationCost(record: Types.AlienRecord): number
	local species = Species.ById[record.Species]
	local base = UpgradeLogic.BaseValue(species.GosmaPerSecond, Rarities.ById[species.Rarity].ValueSeconds)
	return MutationLogic.Cost(base, Economy.MutationCostFraction, Economy.MutationMinCost)
end

-- Paga ao dono o que o alien da câmara já produziu (antes de mudar quanto ele produz).
local function settle(player: Player, data: Types.PlayerData, record: Types.AlienRecord, key: string)
	local now = os.time()
	local pending = Production.Accrued(
		AlienService:GetGosmaPerSecond(record),
		data.ChamberCollectedAt[key] or now,
		now,
		Economy.ChamberAccumulationCapSeconds
	)
	if pending > 0 then
		CurrencyService:Add(player, pending)
	end
end

-- Mutação de graça (Tempestade Radioativa) num alien de câmara: vale na hora, sem tubo.
function AlienService:GrantMutation(player: Player, alienId: string, mutationId: string): boolean
	local data = DataService:GetData(player)
	local record = if data then data.Aliens[alienId] else nil
	local slot = AlienService:GetChamberAlienIdOf(player, alienId)
	if not data or not record or not slot or not Mutations.ById[mutationId] then
		return false
	end
	if not AlienService:IsAvailable(player, alienId) then
		return false
	end
	local key = tostring(slot)
	settle(player, data, record, key)
	record.Mutation = mutationId
	data.ChamberCollectedAt[key] = os.time()
	data.Stats.Mutations += 1
	discover(player, data, record.Species, mutationId)
	AlienService.ChamberChanged:Fire(player, slot, alienId)
	return true
end

-- Aplica uma mutação já sorteada e paga a um alien de câmara. Recolhe o que ele tinha
-- produzido e só volta a produzir depois de `seconds`.
function AlienService:StartMutation(
	player: Player,
	alienId: string,
	mutationId: string,
	seconds: number
): boolean
	local data = DataService:GetData(player)
	local record = if data then data.Aliens[alienId] else nil
	local slot = AlienService:GetChamberAlienIdOf(player, alienId)
	if not data or not record or not slot or not Mutations.ById[mutationId] then
		return false
	end
	if not AlienService:IsAvailable(player, alienId) then
		return false
	end

	local key = tostring(slot)
	settle(player, data, record, key)
	record.Mutation = mutationId
	data.ChamberCollectedAt[key] = os.time() + seconds
	data.Stats.Mutations += 1

	local own = busy[player] or {}
	own[alienId] = true
	busy[player] = own
	AlienService.ChamberChanged:Fire(player, slot, alienId)
	return true
end

function AlienService:FinishMutation(player: Player, alienId: string)
	local own = busy[player]
	if own then
		own[alienId] = nil
	end
	-- Só agora o resultado entra no Catálogo: antes a roleta ainda está girando.
	local data = DataService:GetData(player)
	local record = if data then data.Aliens[alienId] else nil
	if data and record then
		discover(player, data, record.Species, record.Mutation)
	end
	local slot = AlienService:GetChamberAlienIdOf(player, alienId)
	if slot then
		AlienService.ChamberChanged:Fire(player, slot, alienId)
	end
end

-- Vende um alien do jogador (da câmara ou da mochila/reserva) e paga a Gosma. `bonus` multiplica
-- o valor (mercadores). Devolve o valor pago, ou nil se o alien não existe.
function AlienService:Sell(player: Player, alienId: string, bonus: number?): number?
	local data = DataService:GetData(player)
	local record = if data then data.Aliens[alienId] else nil
	if not data or not record or not AlienService:IsAvailable(player, alienId) then
		return nil
	end
	local value = AlienService:GetSellValue(record)
	if bonus then
		value = Merchants.Offer(value, bonus)
	end

	data.Aliens[alienId] = nil
	data.Sealed[alienId] = nil
	local backpackIndex = table.find(data.Backpack, alienId)
	if backpackIndex then
		table.remove(data.Backpack, backpackIndex)
		syncBackpack(player, data)
		AlienService.BackpackChanged:Fire(player)
	end
	for key, placed in data.Chambers do
		if placed == alienId then
			data.Chambers[key] = nil
			data.ChamberCollectedAt[key] = nil
			local slot = tonumber(key)
			if slot then
				AlienService.ChamberChanged:Fire(player, slot, nil)
			end
		end
	end
	if value > 0 then
		CurrencyService:Add(player, value)
	end
	return value
end

function AlienService:GetChamberCount(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	return BaseLevels.List[math.clamp(data.BaseLevel, 1, BaseLevels.Max)].Chambers
end

-- Cria um alien na reserva do jogador. Devolve o id, ou nil se os dados forem inválidos.
function AlienService:Give(player: Player, speciesId: string, mutationId: string?): string?
	local data = DataService:GetData(player)
	if not data or not Species.ById[speciesId] then
		return nil
	end
	if mutationId ~= nil and not Mutations.ById[mutationId] then
		return nil
	end
	local id = tostring(data.NextAlienId)
	data.NextAlienId += 1
	data.Aliens[id] = {
		Species = speciesId,
		Mutation = mutationId,
		CapturedAt = os.time(),
	} :: Types.AlienRecord
	discover(player, data, speciesId, mutationId)
	return id
end

function AlienService:GetAlien(player: Player, alienId: string): Types.AlienRecord?
	local data = DataService:GetData(player)
	return if data then data.Aliens[alienId] else nil
end

function AlienService:GetChamberAlienId(player: Player, slot: number): string?
	local data = DataService:GetData(player)
	return if data then data.Chambers[tostring(slot)] else nil
end

-- O alien está numa câmara deste jogador? Devolve o slot.
function AlienService:GetChamberAlienIdOf(player: Player, alienId: string): number?
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	for key, placed in data.Chambers do
		if placed == alienId then
			return tonumber(key)
		end
	end
	return nil
end

function AlienService:FindFreeSlot(player: Player): number?
	local data = DataService:GetData(player)
	-- A última câmara livre de quem carrega um roubado está guardada para ele.
	if not data or (thefts[player] and AlienService:CountFreeChambers(player) <= 1) then
		return nil
	end
	for slot = 1, AlienService:GetChamberCount(player) do
		if data.Chambers[tostring(slot)] == nil then
			return slot
		end
	end
	return nil
end

-- Coloca um alien da reserva numa câmara livre. A produção começa neste instante.
function AlienService:PlaceInChamber(player: Player, alienId: string, slot: number): boolean
	local data = DataService:GetData(player)
	if not data or data.Aliens[alienId] == nil then
		return false
	end
	if slot < 1 or slot > AlienService:GetChamberCount(player) or slot ~= math.floor(slot) then
		return false
	end
	local key = tostring(slot)
	if data.Chambers[key] ~= nil then
		return false
	end
	for _, placed in data.Chambers do
		if placed == alienId then
			return false
		end
	end
	data.Chambers[key] = alienId
	data.ChamberCollectedAt[key] = os.time()
	AlienService.ChamberChanged:Fire(player, slot, alienId)
	return true
end

return AlienService
