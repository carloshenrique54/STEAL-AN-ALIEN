--!strict
-- Aliens como dados: cada alien tem id, espécie e mutação, guardados no perfil do dono.
-- Aliens fora de câmara ficam apenas em data.Aliens (reserva). Só o servidor cria e move aliens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local BackpackLogic = require(ReplicatedStorage.Shared.Logic.Backpack)
local MutationLogic = require(ReplicatedStorage.Shared.Logic.Mutation)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Production = require(ReplicatedStorage.Shared.Logic.Production)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)

local AlienService = {
	-- Disparado quando o conteúdo de uma câmara muda (slot, alienId ou nil se esvaziou).
	ChamberChanged = Signal.new() :: Signal.Signal<Player, number, string?>,
	-- Disparado quando a Mochila de Contenção muda.
	BackpackChanged = Signal.new() :: Signal.Signal<Player>,
}

-- Aliens dentro da Câmara de Mutação: não produzem e não podem ser vendidos (nem roubados).
-- Só em memória: o resultado já está salvo quando o experimento começa.
local busy: { [Player]: { [string]: boolean } } = {}

-- Replica ao dono a contagem da mochila (atributos do Player, somente leitura no cliente).
local function syncBackpack(player: Player, data: Types.PlayerData)
	player:SetAttribute("BackpackCount", #data.Backpack)
	player:SetAttribute(
		"BackpackCapacity",
		BackpackLogic.Capacity(BackpackConfig.CapacityByLevel, data.Upgrades.Backpack)
	)
end

function AlienService:Init()
	DataService.ProfileLoaded:Connect(syncBackpack)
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

-- Preço de mutar este alien (Gosma). Não depende da mutação que ele já tem.
function AlienService:GetMutationCost(record: Types.AlienRecord): number
	local species = Species.ById[record.Species]
	local base = UpgradeLogic.BaseValue(species.GosmaPerSecond, Rarities.ById[species.Rarity].ValueSeconds)
	return MutationLogic.Cost(base, Economy.MutationCostFraction, Economy.MutationMinCost)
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
	if AlienService:IsBusy(player, alienId) then
		return false
	end

	local key = tostring(slot)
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

	record.Mutation = mutationId
	data.ChamberCollectedAt[key] = now + seconds
	data.Stats.Mutations += 1
	local entry = data.Catalog[record.Species] or {}
	entry[mutationId] = true
	data.Catalog[record.Species] = entry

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
	local slot = AlienService:GetChamberAlienIdOf(player, alienId)
	if slot then
		AlienService.ChamberChanged:Fire(player, slot, alienId)
	end
end

-- Vende um alien do jogador (da câmara ou da mochila/reserva) e paga a Gosma.
-- Devolve o valor pago, ou nil se o alien não existe.
function AlienService:Sell(player: Player, alienId: string): number?
	local data = DataService:GetData(player)
	local record = if data then data.Aliens[alienId] else nil
	if not data or not record or AlienService:IsBusy(player, alienId) then
		return nil
	end
	local value = AlienService:GetSellValue(record)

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
	if not data then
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
