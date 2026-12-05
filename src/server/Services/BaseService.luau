--!strict
-- Base de cada jogador: construída quando ele recebe um terreno, destruída quando sai.
-- O dono sempre (re)aparece no Spawn da própria base.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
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

-- Geometria da sala da base do jogador (coordenadas locais, ver Logic/BaseLayout).
function BaseService:GetRoom(player: Player): BaseLayout.Room?
	local base = bases[player]
	local level = base and base:GetAttribute("Level")
	if type(level) ~= "number" then
		return nil
	end
	return BaseLayout.Room(BaseLevels.List[level].Chambers)
end

-- Posição do mundo nas coordenadas da base do jogador.
function BaseService:ToLocal(player: Player, position: Vector3): Vector3?
	local base = bases[player]
	return if base then base.WorldPivot:PointToObjectSpace(position) else nil
end

function BaseService:ToWorld(player: Player, point: Vector3): Vector3?
	local base = bases[player]
	return if base then base.WorldPivot:PointToWorldSpace(point) else nil
end

-- A posição está dentro da sala da base do jogador (com a folga dada em volta)?
function BaseService:IsInside(player: Player, position: Vector3, margin: number): boolean
	local room = BaseService:GetRoom(player)
	local point = BaseService:ToLocal(player, position)
	if not room or not point then
		return false
	end
	return point.Y > -2 and point.Y < 30 and BaseLayout.Contains(room, point.X, point.Z, margin)
end

-- Onde o dono aparece na própria base, ou nil sem base montada.
function BaseService:GetSpawn(player: Player): CFrame?
	local base = bases[player]
	local spawn = base and base:FindFirstChild("Spawn")
	return if spawn and spawn:IsA("BasePart") then spawn.CFrame + Vector3.new(0, 3, 0) else nil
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
	-- CharacterAdded dispara antes de o Roblox pôr o personagem no SpawnLocation do mapa: mover
	-- cedo demais seria desfeito.
	if not character:IsDescendantOf(Workspace) then
		character.AncestryChanged:Wait()
	end
	task.wait()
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
