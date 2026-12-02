--!strict
-- Aliens como dados: cada alien tem id, espécie e mutação, guardados no perfil do dono.
-- Aliens fora de câmara ficam apenas em data.Aliens (reserva). Só o servidor cria e move aliens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(script.Parent.DataService)

local AlienService = {
	-- Disparado quando o conteúdo de uma câmara muda (slot, alienId ou nil se esvaziou).
	ChamberChanged = Signal.new() :: Signal.Signal<Player, number, string?>,
}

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
