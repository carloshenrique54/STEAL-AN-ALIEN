--!strict
-- Primeira experiência (GDD seção 2): guarda o passo do novato (Logic/Tutorial), põe o montinho
-- de areia dele no Deserto e avança conforme ele captura, descarrega e coleta. A seta e os balões
-- são do cliente (TutorialController), que lê os atributos TutorialStep, MutationState e
-- MutationUnlockIn do Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Species = require(ReplicatedStorage.Shared.Config.Species)
local Config = require(ReplicatedStorage.Shared.Config.Tutorial)
local TutorialLogic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienService = require(script.Parent.AlienService)
local ChamberService = require(script.Parent.ChamberService)
local DataService = require(script.Parent.DataService)
local HarpoonService = require(script.Parent.HarpoonService)
local HuntService = require(script.Parent.HuntService)
local MutationService = require(script.Parent.MutationService)
local PlotService = require(script.Parent.PlotService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local STEP_SECONDS = 0.5

type Mound = { Spot: HuntService.Spot, SpeciesId: string }

local mounds: { [Player]: Mound? } = {}
local lastMutationState: { [Player]: string } = {}

local TutorialService = {}

local function counts(data: Types.PlayerData): (number, number)
	local inChambers = 0
	for _ in data.Chambers do
		inChambers += 1
	end
	return #data.Backpack, inChambers
end

local function removeMound(player: Player)
	local mound = mounds[player]
	mounds[player] = nil
	if mound then
		HuntService:RemovePrivate(mound.Spot)
	end
end

local function speciesFor(step: string): string?
	if step == "Hunt" then
		return Config.FirstSpecies
	elseif step == "Runner" then
		return Config.RunnerSpecies
	end
	return nil
end

-- Mantém no mapa o montinho que o passo atual pede (ou nenhum). Com a mochila cheia não adianta
-- ter montinho: o disparo seria recusado.
local function ensureMound(player: Player, data: Types.PlayerData)
	local speciesId = speciesFor(data.Tutorial.Step)
	local mound = mounds[player]
	if mound and (mound.SpeciesId ~= speciesId or not HuntService:Exists(mound.Spot)) then
		removeMound(player)
		mound = nil
	end
	if mound or not speciesId then
		return
	end
	local plot = PlotService:GetPlot(player)
	if not plot then
		return
	end
	local center = plot.WorldPivot.Position
	local angle = math.atan2(center.Z, center.X)
	if speciesId == Config.RunnerSpecies then
		angle += math.rad(Config.RunnerAngleDegrees)
	end
	local spot = HuntService:CreatePrivate(
		player,
		"Desert",
		math.cos(angle) * Config.MoundRadius,
		math.sin(angle) * Config.MoundRadius,
		speciesId,
		speciesId == Config.FirstSpecies
	)
	mounds[player] = { Spot = spot, SpeciesId = speciesId }
end

local function setStep(player: Player, data: Types.PlayerData, step: string)
	data.Tutorial.Step = step
	player:SetAttribute("TutorialStep", step)
	ensureMound(player, data)
end

local function advance(player: Player, event: TutorialLogic.Event, runner: boolean?)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	local step: TutorialLogic.Step = data.Tutorial.Step :: any
	local following = TutorialLogic.Next(step, event, runner)
	if following ~= step then
		setStep(player, data, following)
	end
end

local function syncMutation(player: Player)
	local state, left = MutationService:GetState(player)
	player:SetAttribute("MutationState", state)
	player:SetAttribute("MutationUnlockIn", math.ceil(left))
	if state == "Free" and lastMutationState[player] == "Locked" then
		NetServer.Send(player, "Toast", "Câmara de Mutação liberada: a primeira é grátis!", "good")
	end
	lastMutationState[player] = state
end

local function update(player: Player)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	local inBackpack, inChambers = counts(data)
	local step = TutorialLogic.Resume(data.Tutorial.Step, inBackpack, inChambers)
	if step ~= data.Tutorial.Step or player:GetAttribute("TutorialStep") ~= step then
		setStep(player, data, step)
	else
		ensureMound(player, data)
	end
	syncMutation(player)
end

-- Debug: recomeça ou encerra o tutorial.
function TutorialService:SetStep(player: Player, step: string)
	local data = DataService:GetData(player)
	if data then
		removeMound(player)
		setStep(player, data, step)
	end
end

function TutorialService:Init()
	HarpoonService.Captured:Connect(function(player, speciesId)
		advance(player, "Captured", Species.ById[speciesId].Behavior == "Corredor")
	end)
	AlienService.ChamberChanged:Connect(function(player, _, alienId)
		if alienId then
			advance(player, "Unloaded")
		end
	end)
	ChamberService.Collected:Connect(function(player)
		advance(player, "Collected")
	end)
end

function TutorialService:Start()
	NetServer.On("TutorialSkip", function(player)
		advance(player, "Skipped")
	end)
	Players.PlayerRemoving:Connect(function(player)
		removeMound(player)
		lastMutationState[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			update(player)
		end
		task.wait(STEP_SECONDS)
	end
end

return TutorialService
