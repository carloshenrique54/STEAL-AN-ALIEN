--!strict
-- Tempestade Radioativa (GDD seção 11): raios verdes atingem uma vez cada alien solto e cada
-- alien de câmara; cada um tem uma chance de ganhar uma mutação aleatória de graça. A mutação
-- nunca piora: só vale se multiplicar mais que a atual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Events).Storm
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local EventEffects = require(ReplicatedStorage.Shared.Logic.EventEffects)
local AlienService = require(script.Parent.Parent.Services.AlienService)
local BaseService = require(script.Parent.Parent.Services.BaseService)
local DataService = require(script.Parent.Parent.Services.DataService)
local HuntService = require(script.Parent.Parent.Services.HuntService)
local MutationService = require(script.Parent.Parent.Services.MutationService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

type Target = {
	Key: string,
	-- Quantos segundos o alvo ainda deve ficar no mundo (nil: não some sozinho).
	StaysFor: number?,
	Strike: () -> (),
}

local endsAt = 0
-- Instante do raio de cada alvo; math.huge depois que ele cai.
local scheduled: { [string]: number } = {}

local RadStorm = {}

local function bolt(position: Vector3, mutationId: string?)
	for _, player in Players:GetPlayers() do
		NetServer.Send(player, "StormStrike", position, mutationId)
	end
end

-- Sorteia o que o raio faz num alien com a mutação `current`: a mutação nova, ou nil.
local function roll(current: string?): string?
	if math.random() >= Config.MutationChance then
		return nil
	end
	local id = MutationService:Roll()
	local multiplier = if current then Mutations.ById[current].Multiplier else nil
	return if EventEffects.IsBetterMutation(multiplier, Mutations.ById[id].Multiplier) then id else nil
end

local function strikeLoose(spot: HuntService.Spot)
	local position = HuntService:GetAlienPosition(spot)
	local alien = spot.Alien
	if not position or not alien then
		return
	end
	local speciesId = alien:GetAttribute("Species") :: string
	local mutationId = roll(spot.Mutation)
	if mutationId then
		HuntService:MutateAlien(spot, mutationId)
	end
	bolt(position, mutationId)
	if not mutationId then
		return
	end
	local name = `{Species.ById[speciesId].DisplayName} {Mutations.ById[mutationId].DisplayName}`
	if spot.ClaimedBy then
		NetServer.Send(spot.ClaimedBy, "Toast", `Raio no alien do seu arpão: agora é um {name}!`, "good")
	end
	MutationService:Announce(`Um {name} está solto no mapa!`, speciesId, mutationId, position)
end

local function chamberPosition(player: Player, slot: number): Vector3?
	local base = BaseService:GetBase(player)
	local chambers = base and base:FindFirstChild("Chambers")
	local chamber = chambers and chambers:FindFirstChild(`Chamber{slot}`)
	local alien = chamber and chamber:FindFirstChild("Alien")
	return if alien and alien:IsA("BasePart") then alien.Position else nil
end

local function strikeChamber(player: Player, slot: number, alienId: string)
	local record = AlienService:GetAlien(player, alienId)
	local position = chamberPosition(player, slot)
	if not record or not position or AlienService:GetChamberAlienIdOf(player, alienId) ~= slot then
		return
	end
	if not AlienService:IsAvailable(player, alienId) then
		return
	end
	local mutationId = roll(record.Mutation)
	if mutationId and not AlienService:GrantMutation(player, alienId, mutationId) then
		mutationId = nil
	end
	bolt(position, mutationId)
	if not mutationId then
		return
	end
	local species = Species.ById[record.Species]
	local name = `{species.DisplayName} {Mutations.ById[mutationId].DisplayName}`
	NetServer.Send(player, "Toast", `Raio radioativo! Seu {species.DisplayName} virou {name}.`, "good")
	MutationService:Announce(
		`{player.DisplayName} ganhou um {name} na tempestade!`,
		record.Species,
		mutationId,
		position
	)
end

local function targets(): { Target }
	local list: { Target } = {}
	for id, spot in HuntService:GetSpots() do
		if spot.State == "Out" then
			table.insert(list, {
				Key = `s{id}`,
				StaysFor = if spot.ClaimedBy then nil else spot.ExpiresAt - os.clock() - 1,
				Strike = function()
					strikeLoose(spot)
				end,
			})
		end
	end
	for _, player in Players:GetPlayers() do
		local data = DataService:GetData(player)
		if not data then
			continue
		end
		for key, alienId in data.Chambers do
			local slot = tonumber(key)
			-- Em experimento ou sendo levado: entra quando voltar para a câmara.
			if slot and AlienService:IsAvailable(player, alienId) then
				table.insert(list, {
					Key = `c{player.UserId}:{alienId}`,
					StaysFor = nil,
					Strike = function()
						strikeChamber(player, slot, alienId)
					end,
				})
			end
		end
	end
	return list
end

function RadStorm.Start(until_: number)
	endsAt = until_
	table.clear(scheduled)
end

function RadStorm.Step(now: number)
	local last = endsAt - Config.EndMarginSeconds
	for _, target in targets() do
		local at = scheduled[target.Key]
		if not at then
			-- Um alien solto precisa ser atingido antes de voltar a se esconder.
			local latest = if target.StaysFor then math.min(last, now + target.StaysFor) else last
			scheduled[target.Key] = EventEffects.StrikeAt(now, latest, math.random())
		elseif now >= at then
			scheduled[target.Key] = math.huge
			target.Strike()
		end
	end
end

function RadStorm.Stop()
	table.clear(scheduled)
end

return RadStorm
