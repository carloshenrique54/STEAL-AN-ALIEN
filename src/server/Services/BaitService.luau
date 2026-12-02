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
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local HarpoonService = require(script.Parent.HarpoonService)
local HuntService = require(script.Parent.HuntService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local BaitService = {}

local cooldownUntil: { [Player]: number } = {}

local function notice(player: Player, text: string)
	NetServer.Send(player, "Notice", text)
end

local function onThrow(player: Player, ...: any)
	local baitId, direction = ...
	local bait = Baits.ById[baitId :: string]
	local now = os.clock()
	if not bait or now < (cooldownUntil[player] or 0) or HarpoonService:IsPulling(player) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart")) or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not DataService:GetData(player) then
		return
	end
	cooldownUntil[player] = now + Hunt.BaitThrowCooldownSeconds

	local useFree = false
	if bait.FreeEverySeconds then
		local readyAt = player:GetAttribute("FreeBaitReadyAt")
		useFree = type(readyAt) ~= "number" or Workspace:GetServerTimeNow() >= readyAt
	end
	if not useFree and CurrencyService:Get(player) < bait.Price then
		notice(player, `Gosma insuficiente para a isca {bait.DisplayName} ({bait.Price}).`)
		return
	end

	local origin = root.Position + Vector3.new(0, Harpoon.EyeHeight, 0)
	local dir = direction :: Vector3
	local candidates: { Aim.Candidate } = {}
	for id, spot in HuntService:GetSpots() do
		if spot.State == "Hidden" and spot.BaitedBy == nil and spot.ClaimedBy == nil then
			table.insert(
				candidates,
				{ Id = id, X = spot.Position.X, Y = spot.Position.Y, Z = spot.Position.Z }
			)
		end
	end
	local targetId = Aim.PickTarget(
		{ X = origin.X, Y = origin.Y, Z = origin.Z },
		{ X = dir.X, Y = dir.Y, Z = dir.Z },
		candidates,
		Hunt.BaitRange,
		math.rad(Hunt.BaitConeHalfAngleDegrees)
	)
	local spot = if targetId then HuntService:GetSpots()[targetId] else nil
	if not spot then
		notice(player, "Nenhum esconderijo por perto. Mire numa rocha a até 30 studs.")
		return
	end
	if not HuntService:CanBait() then
		notice(player, "Já há aliens demais soltos no mapa. Tente de novo em instantes.")
		return
	end

	local delay = Hunt.BaitDelayMinSeconds
		+ math.random() * (Hunt.BaitDelayMaxSeconds - Hunt.BaitDelayMinSeconds)
	if not HuntService:Bait(spot, player, bait.Multipliers, delay) then
		return
	end
	if useFree then
		player:SetAttribute(
			"FreeBaitReadyAt",
			Workspace:GetServerTimeNow() + (bait.FreeEverySeconds :: number)
		)
	elseif not CurrencyService:TrySpend(player, bait.Price) then
		-- Perdeu a Gosma entre a checagem e a cobrança: o esconderijo fica sem isca.
		spot.BaitedBy = nil
		spot.BaitMultipliers = nil
		spot.EmergeAt = 0
		if spot.BaitPart then
			spot.BaitPart:Destroy()
			spot.BaitPart = nil
		end
		spot.Model:SetAttribute("Baited", nil)
	end
end

function BaitService:Init()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("FreeBaitReadyAt", 0)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("FreeBaitReadyAt", 0)
	end
	Players.PlayerRemoving:Connect(function(player)
		cooldownUntil[player] = nil
	end)
end

function BaitService:Start()
	NetServer.On("BaitThrow", onThrow)
end

return BaitService
