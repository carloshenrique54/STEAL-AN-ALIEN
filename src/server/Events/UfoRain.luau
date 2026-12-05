--!strict
-- Chuva de OVNIs (GDD seção 11): um OVNI voa sobre a Cratera e solta cápsulas com aliens já fora
-- do esconderijo, com chance de Rare ou melhor dobrada. Enquanto dura, as cercas do caminho caem
-- para todo mundo; as rochas das zonas continuam exigindo a credencial.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Events).Ufo
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local EventEffects = require(ReplicatedStorage.Shared.Logic.EventEffects)
local SpotPlacement = require(ReplicatedStorage.Shared.Logic.SpotPlacement)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local HuntService = require(script.Parent.Parent.Services.HuntService)
local ZoneService = require(script.Parent.Parent.Services.ZoneService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local nextDrop = 0
local endsAt = 0
local falling = 0
-- Muda a cada começo e fim: cápsulas e fechamentos agendados de uma rodada antiga são ignorados.
local round = 0

local UfoRain = {}

local function toast(text: string, kind: string)
	for _, player in Players:GetPlayers() do
		NetServer.Send(player, "Toast", text, kind)
	end
end

local function drop(now: number)
	local ox, oy, oz =
		EventEffects.UfoOffset(Config.FlightRadius, Config.FlightHeight, Config.FlightLapSeconds, now)
	local landing = SpotPlacement.RandomPointInAnnulus(
		Config.LandingInnerRadius,
		Config.LandingOuterRadius,
		math.random(),
		math.random()
	)
	local from = Vector3.new(ox, Plots.GroundY + oy, oz)
	local to = Vector3.new(landing.X, Plots.GroundY + Ground.Height(landing.X, landing.Z), landing.Z)
	for _, player in Players:GetPlayers() do
		NetServer.Send(player, "CapsuleDrop", from, to, Config.FallSeconds)
	end

	falling += 1
	local mine = round
	task.delay(Config.FallSeconds, function()
		if round ~= mine then
			return
		end
		falling -= 1
		local speciesId = HuntService:RollSpecies(Config.Zone, Config.Multipliers)
		HuntService:DropCapsule(Config.Zone, landing.X, landing.Z, speciesId, Config.CapsuleOutsideSeconds)
	end)
end

function UfoRain.Start(until_: number)
	round += 1
	falling = 0
	endsAt = until_
	nextDrop = Workspace:GetServerTimeNow() + 1
	ZoneService:SetOpen(Config.OpenZones, true)
end

function UfoRain.Step(now: number)
	if now < nextDrop or now > endsAt - Config.LastDropMarginSeconds then
		return
	end
	nextDrop = now + Config.DropIntervalSeconds
	if HuntService:CountCapsules() + falling < Config.MaxCapsules then
		drop(now)
	end
end

-- As cercas ficam abertas mais um pouco, e enquanto alguém ainda puxa um alien de cápsula.
function UfoRain.Stop()
	round += 1
	falling = 0
	HuntService:ClearCapsules()
	toast(`Os muros voltam em {Config.CloseGraceSeconds} s: saia das zonas que não são suas!`, "info")
	local mine = round
	task.spawn(function()
		task.wait(Config.CloseGraceSeconds)
		while round == mine and select(2, HuntService:CountCapsules()) > 0 do
			task.wait(0.5)
		end
		if round == mine then
			ZoneService:SetOpen(Config.OpenZones, false)
		end
	end)
end

return UfoRain
