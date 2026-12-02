--!strict
-- Aliens como dados: cada alien tem id, espécie e mutação, guardados no perfil do dono.
-- Aliens fora de câmara ficam apenas em data.Aliens (reserva). Só o servidor cria e move aliens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local BackpackLogic = require(ReplicatedStorage.Shared.Logic.Backpack)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(script.Parent.DataService)

local AlienService = {
	-- Disparado quando o conteúdo de uma câmara muda (slot, alienId ou nil se esvaziou).
	ChamberChanged = Signal.new() :: Signal.Signal<Player, number, string?>,
	-- Disparado quando a Mochila de Contenção muda.
	BackpackChanged = Signal.new() :: Signal.Signal<Player>,
}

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
