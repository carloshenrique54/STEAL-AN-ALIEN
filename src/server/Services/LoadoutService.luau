--!strict
-- Aparência do caçador (Config/Loadout): grava a escolha, replica nos atributos do Player
-- (GearTool, GearToolColor, GearPack, GearPackColor, GearWatch, GearWatchColor, GearChosen) e põe
-- a ferramenta na mão do personagem. A mochila nas costas é do BackpackService, que escuta Changed,
-- e o relógio é do WatchService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Loadout)
local Logic = require(ReplicatedStorage.Shared.Logic.Loadout)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local DataService = require(script.Parent.DataService)
local HarpoonService = require(script.Parent.HarpoonService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local LoadoutService = {
	-- A escolha de um jogador mudou.
	Changed = Signal.new() :: Signal.Signal<Player>,
}

local function sync(player: Player, data: Types.PlayerData)
	local loadout = data.Loadout
	player:SetAttribute("GearTool", loadout.Tool)
	player:SetAttribute("GearToolColor", loadout.ToolColor)
	player:SetAttribute("GearPack", loadout.Pack)
	player:SetAttribute("GearPackColor", loadout.PackColor)
	player:SetAttribute("GearWatch", loadout.Watch)
	player:SetAttribute("GearWatchColor", loadout.WatchColor)
	player:SetAttribute("GearChosen", loadout.Chosen)
end

-- Com um alien roubado nos braços, ou no golpe do Bastão, a ferramenta some.
local function setStowed(player: Player)
	local character = player.Character
	local tool = character and character:FindFirstChild(Gear.ToolName)
	if not tool then
		return
	end
	local stowed = player:GetAttribute("CarryingFrom") ~= nil or player:GetAttribute("ToolStowed") == true
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= Gear.MuzzleName then
			local shown = part:GetAttribute("Shown")
			if type(shown) ~= "number" then
				shown = part.Transparency
				part:SetAttribute("Shown", shown)
			end
			part.Transparency = if stowed then 1 else shown :: number
		end
	end
end

-- Espera a mão do personagem aparecer.
local function waitForHand(character: Model): (BasePart?, CFrame)
	for _ = 1, 50 do
		local hand, offset = Gear.HandOf(character)
		if hand or character.Parent == nil then
			return hand, offset
		end
		task.wait(0.1)
	end
	return nil, CFrame.identity
end

local function refreshTool(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local hand, offset = waitForHand(character)
	local data = DataService:GetData(player)
	if not hand or not data or player.Character ~= character then
		return
	end
	local old = character:FindFirstChild(Gear.ToolName)
	if old then
		old:Destroy()
	end
	local origin = hand.CFrame * offset
	local model = Gear.Tool(data.Loadout.Tool, data.Loadout.ToolColor, origin)
	Gear.Weld(model, hand, origin)
	model.Parent = character
	setStowed(player)
end

local function onSet(player: Player, ...: any)
	local tool, toolColor, pack, packColor, watch, watchColor = ...
	local data = DataService:GetData(player)
	-- No meio de um puxão a ferramenta não troca (o cabo está preso nela).
	if not data or HarpoonService:IsPulling(player) then
		return
	end
	local choice: Logic.Choice = {
		Tool = tool :: string,
		ToolColor = toolColor :: string,
		Pack = pack :: string,
		PackColor = packColor :: string,
		Watch = watch :: string,
		WatchColor = watchColor :: string,
	}
	if not Logic.Valid(Config, choice) then
		return
	end
	data.Loadout.Tool = choice.Tool
	data.Loadout.ToolColor = choice.ToolColor
	data.Loadout.Pack = choice.Pack
	data.Loadout.PackColor = choice.PackColor
	data.Loadout.Watch = choice.Watch
	data.Loadout.WatchColor = choice.WatchColor
	data.Loadout.Chosen = true
	sync(player, data)
	task.spawn(refreshTool, player)
	LoadoutService.Changed:Fire(player)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function()
		refreshTool(player)
	end)
	for _, name in { "CarryingFrom", "ToolStowed" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			setStowed(player)
		end)
	end
	if player.Character then
		task.spawn(refreshTool, player)
	end
end

-- Guarda a ferramenta por um instante (a mão está ocupada com outra coisa).
function LoadoutService:Stow(player: Player, seconds: number)
	player:SetAttribute("ToolStowed", true)
	task.delay(seconds, function()
		player:SetAttribute("ToolStowed", nil)
	end)
end

function LoadoutService:Init()
	DataService.ProfileLoaded:Connect(function(player, data)
		data.Loadout = Logic.Sanitize(Config, data.Loadout)
		sync(player, data)
		task.spawn(refreshTool, player)
	end)
end

function LoadoutService:Start()
	NetServer.On("LoadoutSet", onSet)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return LoadoutService
