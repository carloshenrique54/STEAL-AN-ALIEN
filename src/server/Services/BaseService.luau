--!strict
-- Base de cada jogador: construída quando ele recebe um terreno, destruída quando sai.
-- O dono sempre (re)aparece no Spawn da própria base.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local BaseBuilder = require(script.Parent.Parent.Base.BaseBuilder)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local bases: { [Player]: Model } = {}

local BaseService = {
	-- Disparado quando a base do jogador termina de ser montada (para povoar câmaras etc.).
	Built = Signal.new() :: Signal.Signal<Player, Model>,
}

function BaseService:GetBase(player: Player): Model?
	return bases[player]
end

local function moveToBase(player: Player, character: Model)
	local base = bases[player]
	local spawn = base and base:FindFirstChild("Spawn")
	if not spawn or not spawn:IsA("BasePart") then
		return
	end
	if not character:WaitForChild("HumanoidRootPart", 10) then
		return
	end
	if bases[player] == base and character.Parent ~= nil then
		character:PivotTo(spawn.CFrame + Vector3.new(0, 3, 0))
	end
end

local function build(player: Player, plot: Model)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	local base = BaseBuilder.Build(data.BaseLevel, plot.WorldPivot, player.DisplayName)
	base:SetAttribute("OwnerUserId", player.UserId)
	base.Parent = plot
	bases[player] = base
	BaseService.Built:Fire(player, base)

	local character = player.Character
	if character then
		task.spawn(moveToBase, player, character)
	end
end

-- Refaz a base no mesmo terreno (ex.: depois de subir de nível). Aliens e painéis são
-- recriados pelos serviços que escutam Built; o dono volta ao Spawn da base nova.
function BaseService:Rebuild(player: Player)
	local plot = PlotService:GetPlot(player)
	local old = bases[player]
	if not plot or not old then
		return
	end
	old:Destroy()
	bases[player] = nil
	build(player, plot)
end

local function destroy(player: Player)
	local base = bases[player]
	bases[player] = nil
	if base then
		base:Destroy()
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		moveToBase(player, character)
	end)
end

function BaseService:Init()
	PlotService.Assigned:Connect(build)
	PlotService.Released:Connect(destroy)
end

function BaseService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return BaseService
