--!strict
-- Terrenos: cria as âncoras dos 8 terrenos, atribui um livre quando o perfil do jogador
-- carrega e libera quando ele sai. A base em si é responsabilidade do BaseService.
-- Replicação: Plot.OwnerUserId (0 = livre) e Player.PlotIndex.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local PlotsConfig = require(ReplicatedStorage.Shared.Config.Plots)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local DataService = require(script.Parent.DataService)

local SAND_COLOR = Color3.fromRGB(233, 160, 92)

local plots: { Model } = {}
local owners: { [number]: Player } = {}
local plotOf: { [Player]: number } = {}

local PlotService = {
	Assigned = Signal.new() :: Signal.Signal<Player, Model>,
	Released = Signal.new() :: Signal.Signal<Player, Model>,
}

local function createPlot(index: number, parent: Instance): Model
	local point = BaseLayout.PlotPosition(index, PlotsConfig.Count, PlotsConfig.RingRadius)
	local center = Vector3.new(point.X, PlotsConfig.GroundY, point.Z)
	local pivot = CFrame.lookAt(center, Vector3.new(0, PlotsConfig.GroundY, 0))

	local plot = Instance.new("Model")
	plot.Name = `Plot{index}`
	plot.WorldPivot = pivot

	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = Vector3.new(PlotsConfig.Size, 1, PlotsConfig.Size)
	ground.CFrame = pivot * CFrame.new(0, -0.5, 0)
	ground.Color = SAND_COLOR
	ground.Material = Enum.Material.Sand
	ground.Parent = plot

	plot.PrimaryPart = ground
	plot:SetAttribute("PlotIndex", index)
	plot:SetAttribute("OwnerUserId", 0)
	plot.Parent = parent
	return plot
end

function PlotService:GetPlot(player: Player): Model?
	local index = plotOf[player]
	return if index then plots[index] else nil
end

function PlotService:GetOwner(plot: Model): Player?
	local index = table.find(plots, plot)
	return if index then owners[index] else nil
end

local function assign(player: Player)
	if plotOf[player] or player.Parent ~= Players then
		return
	end
	for index, plot in plots do
		if not owners[index] then
			owners[index] = player
			plotOf[player] = index
			plot:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("PlotIndex", index)
			PlotService.Assigned:Fire(player, plot)
			return
		end
	end
	player:Kick("Servidor cheio: nenhum terreno livre. Entre em outro servidor.")
end

local function release(player: Player)
	local index = plotOf[player]
	if not index then
		return
	end
	plotOf[player] = nil
	owners[index] = nil
	local plot = plots[index]
	plot:SetAttribute("OwnerUserId", 0)
	PlotService.Released:Fire(player, plot)
end

function PlotService:Init()
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	for index = 1, PlotsConfig.Count do
		plots[index] = createPlot(index, folder)
	end
	folder.Parent = Workspace

	DataService.ProfileLoaded:Connect(function(player)
		assign(player)
	end)
end

function PlotService:Start()
	Players.PlayerRemoving:Connect(release)
end

return PlotService
