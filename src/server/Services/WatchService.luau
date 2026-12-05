--!strict
-- O relógio no pulso esquerdo de cada personagem (Logic/WatchLayout) e o atributo WatchOpen, que
-- só serve para os outros verem quem está olhando para ele. Nada de jogo depende disso.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WatchLayout = require(ReplicatedStorage.Shared.Logic.WatchLayout)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local NAME = "Watch"

local WatchService = {}

local function armOf(character: Model): BasePart?
	for _ = 1, 50 do
		local arm = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm")
		if arm and arm:IsA("BasePart") then
			return arm
		end
		if not character.Parent then
			return nil
		end
		task.wait(0.1)
	end
	return nil
end

local function attach(player: Player, character: Model)
	-- A aparência do avatar muda o tamanho do braço.
	for _ = 1, 50 do
		if player:HasAppearanceLoaded() then
			break
		end
		task.wait(0.1)
	end
	local arm = armOf(character)
	if not arm or player.Character ~= character or character:FindFirstChild(NAME) then
		return
	end
	-- No R6 o braço é uma peça só: o relógio fica na metade de baixo.
	local whole = arm.Name == "Left Arm"
	local length = if whole then arm.Size.Y / 2 else arm.Size.Y
	local lower = if whole then -arm.Size.Y / 4 else 0

	local model = Instance.new("Model")
	model.Name = NAME
	for _, spec in WatchLayout.Pieces(arm.Size.X, length, arm.Size.Z) do
		local part = Instance.new("Part")
		part.Name = spec.Name
		part.Size = Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3])
		part.Color = Color3.fromHex(spec.Color)
		part.Material = if spec.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		local offset = CFrame.new(spec.Offset[1], spec.Offset[2] + lower, spec.Offset[3])
		part.CFrame = arm.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = arm
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = model
	end
	model.Parent = character
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("WatchOpen", nil)
		attach(player, character)
	end)
	if player.Character then
		task.spawn(attach, player, player.Character)
	end
end

function WatchService:Start()
	NetServer.On("WatchState", function(player: Player, ...: any)
		local open = ...
		player:SetAttribute("WatchOpen", if open == true then true else nil)
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return WatchService
