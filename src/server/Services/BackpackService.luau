--!strict
-- Mochila de Contenção: tanque nas costas do jogador (visual provisório) e Painel de Descarga
-- na base. Descarregar coloca cada alien da mochila numa câmara livre; o que não couber fica
-- na mochila ("Venda um alien ou compre uma câmara"). A mochila é salva no perfil, então um
-- jogador que sai com aliens nela os encontra na próxima entrada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local VISUAL_NAME = "BackpackVisual"
local TANK_SIZE = Vector3.new(1.8, 2.4, 1)
local BALL_SIZE = 0.9

local BackpackService = {}

local function getTorso(character: Model): BasePart?
	for _ = 1, 50 do
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso
		end
		task.wait(0.1)
		if character.Parent == nil then
			return nil
		end
	end
	return nil
end

local function weldPart(part: BasePart, torso: BasePart, offset: CFrame)
	part.CFrame = torso.CFrame * offset
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = part
	weld.Parent = part
end

-- Tanque nas costas com uma bolinha por alien dentro (a animação "se debatendo" entra com a arte).
local function refreshVisual(player: Player)
	local character = player.Character
	local data = DataService:GetData(player)
	if not character or not data then
		return
	end
	local torso = getTorso(character)
	if not torso then
		return
	end
	local old = character:FindFirstChild(VISUAL_NAME)
	if old then
		old:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = VISUAL_NAME

	local tank = Instance.new("Part")
	tank.Name = "Tank"
	tank.Size = TANK_SIZE
	tank.Color = Color3.fromRGB(190, 240, 255)
	tank.Material = Enum.Material.Glass
	tank.Transparency = 0.5
	tank.Parent = model
	weldPart(tank, torso, CFrame.new(0, 0, torso.Size.Z / 2 + TANK_SIZE.Z / 2))

	for index, alienId in data.Backpack do
		local record = data.Aliens[alienId]
		if record then
			local ball = Instance.new("Part")
			ball.Name = "Alien"
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.one * BALL_SIZE
			ball.Material = Enum.Material.SmoothPlastic
			ball.Color = Color3.fromHex(Rarities.ById[Species.ById[record.Species].Rarity].Color)
			ball.Parent = model
			local y = TANK_SIZE.Y / 2 - BALL_SIZE * (index - 0.5) - 0.1
			weldPart(ball, torso, CFrame.new(0, y, torso.Size.Z / 2 + TANK_SIZE.Z / 2))
		end
	end

	model.Parent = character
end

local function unload(player: Player)
	local carried = #AlienService:GetBackpack(player)
	if carried == 0 then
		NetServer.Send(player, "Notice", "Sua mochila está vazia.")
		return
	end
	local placed, remaining = AlienService:UnloadBackpack(player)
	if remaining > 0 then
		NetServer.Send(
			player,
			"Notice",
			`Descarregou {placed}. Câmaras cheias: venda um alien ou compre uma câmara ({remaining} na mochila).`
		)
	else
		NetServer.Send(player, "Notice", `Descarregou {placed} alien(s) nas câmaras.`)
	end
end

local function buildUnloadUi(player: Player, base: Model)
	local panel = base:FindFirstChild("UnloadPanel")
	if not panel or not panel:IsA("BasePart") then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Descarregar Mochila"
	prompt.ObjectText = "Painel de Descarga"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(who: Player)
		-- Só o dono descarrega na própria base.
		if who == player then
			unload(player)
		end
	end)
	prompt.Parent = panel

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 140, 0)
	label.TextStrokeTransparency = 0
	label.Text = "Descarregar Mochila"
	label.Parent = gui
	gui.Parent = panel
end

function BackpackService:Init()
	BaseService.Built:Connect(buildUnloadUi)
	AlienService.BackpackChanged:Connect(refreshVisual)
	DataService.ProfileLoaded:Connect(function(player)
		task.spawn(refreshVisual, player)
	end)
end

function BackpackService:Start()
	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function()
			refreshVisual(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return BackpackService
