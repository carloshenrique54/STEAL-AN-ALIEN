--!strict
-- O relógio no pulso esquerdo de cada personagem, no modelo e na cor escolhidos (atributos
-- GearWatch e GearWatchColor), e o atributo WatchOpen, que só serve para os outros verem quem está
-- olhando para ele. Nada de jogo depende disso.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local WatchService = {}

local function forearmOf(character: Model): (BasePart?, number, number)
	for _ = 1, 50 do
		local arm, length, middle = Gear.ForearmOf(character)
		if arm or not character.Parent then
			return arm, length, middle
		end
		task.wait(0.1)
	end
	return nil, 0, 0
end

local function attach(player: Player, character: Model)
	-- A aparência do avatar muda o tamanho do braço.
	for _ = 1, 50 do
		if player:HasAppearanceLoaded() then
			break
		end
		task.wait(0.1)
	end
	local arm, length, middle = forearmOf(character)
	if not arm or player.Character ~= character then
		return
	end
	local old = character:FindFirstChild(Gear.WatchName)
	if old then
		old:Destroy()
	end
	local origin = arm.CFrame * CFrame.new(0, middle, 0)
	local model = Gear.Watch(
		player:GetAttribute("GearWatch"),
		player:GetAttribute("GearWatchColor"),
		Vector3.new(arm.Size.X, length, arm.Size.Z),
		origin
	)
	Gear.Weld(model, arm, origin)
	model.Parent = character
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("WatchOpen", nil)
		attach(player, character)
	end)
	-- A escolha mudou (ou o perfil carregou): troca o relógio no pulso. Os dois atributos mudam
	-- juntos; adiar junta tudo numa troca só.
	local pending = false
	local function refresh()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if player.Character then
				attach(player, player.Character)
			end
		end)
	end
	player:GetAttributeChangedSignal("GearWatch"):Connect(refresh)
	player:GetAttributeChangedSignal("GearWatchColor"):Connect(refresh)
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
