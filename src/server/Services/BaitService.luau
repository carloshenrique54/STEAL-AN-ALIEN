--!strict
-- Iscas: o cliente só pede "joguei a isca X olhando para cá". O servidor escolhe o esconderijo
-- (mira assistida), cobra, confere a vaga de aliens soltos e agenda a saída do alien.
-- A isca Comum é grátis a cada Baits.FreeEverySeconds (atributo FreeBaitReadyAt no Player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local Hunt = require(ReplicatedStorage.Shared.Config.Hunt)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local BaitShop = require(ReplicatedStorage.Shared.Logic.BaitShop)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienService = require(script.Parent.AlienService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local HarpoonService = require(script.Parent.HarpoonService)
local HuntService = require(script.Parent.HuntService)
local ZoneService = require(script.Parent.ZoneService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local BaitService = {}

local cooldownUntil: { [Player]: number } = {}

local function notice(player: Player, text: string)
	NetServer.Send(player, "Notice", text)
end

-- Replica o estoque ao dono (atributos BaitStock_<Id> do Player, somente leitura no cliente).
local function syncStock(player: Player, data: Types.PlayerData)
	for _, bait in Baits.List do
		player:SetAttribute(`BaitStock_{bait.Id}`, data.BaitStock[bait.Id] or 0)
	end
end

local function onThrow(player: Player, ...: any)
	local baitId, direction = ...
	local bait = Baits.ById[baitId :: string]
	local now = os.clock()
	if
		not bait
		or now < (cooldownUntil[player] or 0)
		or HarpoonService:IsPulling(player)
		or AlienService:IsCarrying(player)
		or Steal.IsStunned(player:GetAttribute("StunnedUntil"), Workspace:GetServerTimeNow())
	then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart")) or not humanoid or humanoid.Health <= 0 then
		return
	end
	local data = DataService:GetData(player)
	if not data then
		return
	end
	cooldownUntil[player] = now + Hunt.BaitThrowCooldownSeconds

	local origin = root.Position + Vector3.new(0, Harpoon.EyeHeight, 0)
	local dir = direction :: Vector3
	local candidates: { Aim.Candidate } = {}
	local empties: { Aim.Candidate } = {}
	for id, spot in HuntService:GetSpots() do
		if
			spot.State == "Hidden"
			and spot.BaitedBy == nil
			and spot.ClaimedBy == nil
			and HuntService:CanUse(spot, player)
			and ZoneService:CanHunt(player, spot.Zone)
		then
			table.insert(
				if spot.Occupied then candidates else empties,
				{ Id = id, X = spot.Position.X, Y = spot.Position.Y, Z = spot.Position.Z }
			)
		end
	end
	local function aimAt(list: { Aim.Candidate })
		return Aim.PickTarget(
			{ X = origin.X, Y = origin.Y, Z = origin.Z },
			{ X = dir.X, Y = dir.Y, Z = dir.Z },
			list,
			Hunt.BaitRange,
			math.rad(Hunt.BaitConeHalfAngleDegrees)
		)
	end
	local targetId = aimAt(candidates)
	local spot = if targetId then HuntService:GetSpots()[targetId] else nil
	if not spot then
		-- Rocha vazia não gasta isca.
		notice(
			player,
			if aimAt(empties)
				then "Essa rocha está vazia. Siga o Detector."
				else "Nenhum esconderijo por perto. Mire numa rocha a até 30 studs."
		)
		return
	end
	-- No montinho do tutorial a isca não gasta estoque nem a grátis.
	local tutorial = spot.Owner == player
	local useFree = false
	if bait.FreeEverySeconds then
		local readyAt = player:GetAttribute("FreeBaitReadyAt")
		useFree = type(readyAt) ~= "number" or Workspace:GetServerTimeNow() >= readyAt
	end
	if not tutorial and not useFree and (data.BaitStock[bait.Id] or 0) <= 0 then
		notice(player, `Você não tem iscas {bait.DisplayName}. Compre na loja de iscas.`)
		return
	end
	if not tutorial and not HuntService:CanBait() then
		notice(player, "Já há aliens demais soltos no mapa. Tente de novo em instantes.")
		return
	end

	local delay = if tutorial
		then Tutorial.BaitDelaySeconds
		else Hunt.BaitDelayMinSeconds + math.random() * (Hunt.BaitDelayMaxSeconds - Hunt.BaitDelayMinSeconds)
	if not HuntService:Bait(spot, player, bait.Multipliers, delay, bait.Color) then
		return
	end
	if tutorial then
		return
	end
	if useFree then
		player:SetAttribute(
			"FreeBaitReadyAt",
			Workspace:GetServerTimeNow() + (bait.FreeEverySeconds :: number)
		)
	else
		-- Sem yield entre a checagem do estoque e este consumo.
		data.BaitStock[bait.Id] = (data.BaitStock[bait.Id] or 0) - 1
		syncStock(player, data)
	end
end

-- Compra até `quantity` iscas pelo preço dado (loja ou mercador), até onde a Gosma e o estoque
-- deixarem. Devolve quantas entraram.
function BaitService:Buy(player: Player, baitId: string, quantity: number, price: number): number
	local bait = Baits.ById[baitId]
	local data = DataService:GetData(player)
	if not bait or not data then
		return 0
	end
	local stock = data.BaitStock[bait.Id] or 0
	local plan = BaitShop.Plan(CurrencyService:Get(player), stock, price, quantity, Baits.MaxStock)
	if plan.Count > 0 and CurrencyService:TrySpend(player, plan.Cost) then
		data.BaitStock[bait.Id] = stock + plan.Count
		syncStock(player, data)
		local partial = if plan.Limit == "Full"
			then " (estoque cheio)"
			elseif plan.Limit == "Poor" then " (acabou a Gosma)"
			else ""
		notice(player, `Comprou {plan.Count}x isca {bait.DisplayName} (-{plan.Cost} Gosma){partial}.`)
		return plan.Count
	elseif plan.Limit == "Full" then
		notice(player, `Estoque de iscas {bait.DisplayName} cheio ({Baits.MaxStock}).`)
	else
		notice(player, `Gosma insuficiente para a isca {bait.DisplayName} ({price}).`)
	end
	return 0
end

local function onBuy(player: Player, ...: any)
	local baitId, quantity = ...
	local bait = Baits.ById[baitId :: string]
	if bait and table.find(Baits.BuyQuantities, quantity :: number) then
		BaitService:Buy(player, bait.Id, quantity :: number, bait.Price)
	end
end

function BaitService:Init()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("FreeBaitReadyAt", 0)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("FreeBaitReadyAt", 0)
	end
	DataService.ProfileLoaded:Connect(syncStock)
	Players.PlayerRemoving:Connect(function(player)
		cooldownUntil[player] = nil
	end)
end

function BaitService:Start()
	NetServer.On("BaitThrow", onThrow)
	NetServer.On("BaitBuy", onBuy)
end

return BaitService
