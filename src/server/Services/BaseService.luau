--!strict
-- Base de cada jogador: construída quando ele recebe um terreno, destruída quando sai.
-- O dono sempre (re)aparece no Spawn da própria base.

local Players = game:GetService("Players")

local BaseBuilder = require(script.Parent.Parent.Base.BaseBuilder)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local bases: { [Player]: Model } = {}

local BaseService = {}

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

	local character = player.Character
	if character then
		task.spawn(moveToBase, player, character)
	end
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
