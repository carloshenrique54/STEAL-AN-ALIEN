--!strict
-- Mochila de Contenção: tanque nas costas do jogador (visual provisório) e Painel de Descarga
-- na base. Descarregar coloca cada alien da mochila numa câmara livre. Com as câmaras cheias, o
-- que sobra aparece numa janela: vender o alien da mochila, ou trocá-lo pelo que menos produz
-- (vendido no lugar). Só vale junto ao próprio painel. A mochila é salva no perfil, então um
-- jogador que sai com aliens nela os encontra na próxima entrada.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local BackpackLogic = require(ReplicatedStorage.Shared.Logic.Backpack)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local VISUAL_NAME = "BackpackVisual"
local TANK = BackpackConfig.Tank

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

	local back = torso.Size.Z / 2 + TANK.Depth / 2
	local tank = Instance.new("Part")
	tank.Name = "Tank"
	tank.Size = Vector3.new(TANK.Width, TANK.Height, TANK.Depth)
	tank.Color = Color3.fromRGB(190, 240, 255)
	tank.Material = Enum.Material.Glass
	tank.Transparency = 0.5
	tank.Parent = model
	weldPart(tank, torso, CFrame.new(0, 0, back))

	local capacity = AlienService:GetBackpackCapacity(player)
	for index, alienId in data.Backpack do
		local record = data.Aliens[alienId]
		if record then
			local ball = Instance.new("Part")
			ball.Name = "Alien"
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.one * TANK.BallSize
			ball.Material = Enum.Material.SmoothPlastic
			ball.Color = Color3.fromHex(Rarities.ById[Species.ById[record.Species].Rarity].Color)
			ball.Parent = model
			local x, y = BackpackLogic.BallOffset(index, capacity, TANK.Columns, TANK.BallStep)
			weldPart(ball, torso, CFrame.new(x, y, back))
		end
	end

	model.Parent = character
end

-- O que a janela de base cheia mostra sobre um alien.
local function describe(player: Player, alienId: string): { [string]: any }?
	local record = AlienService:GetAlien(player, alienId)
	if not record then
		return nil
	end
	return {
		Id = alienId,
		Species = record.Species,
		Mutation = record.Mutation,
		GosmaPerSecond = AlienService:GetGosmaPerSecond(record),
		Value = AlienService:GetSellValue(record),
	}
end

local function sendLeftovers(player: Player)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	local carried = {}
	for _, alienId in data.Backpack do
		table.insert(carried, describe(player, alienId))
	end
	local producers: { BackpackLogic.Producer } = {}
	for slot = 1, AlienService:GetChamberCount(player) do
		local alienId = data.Chambers[tostring(slot)]
		local record = if alienId then data.Aliens[alienId] else nil
		if alienId and record and AlienService:IsAvailable(player, alienId) then
			table.insert(
				producers,
				{ AlienId = alienId, GosmaPerSecond = AlienService:GetGosmaPerSecond(record) }
			)
		end
	end
	local weakest = BackpackLogic.Weakest(producers)
	NetServer.Send(player, "BackpackLeftovers", carried, weakest and describe(player, weakest.AlienId))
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
			`Descarregou {placed}. Câmaras cheias: venda ou troque os {remaining} da mochila.`
		)
		sendLeftovers(player)
	else
		NetServer.Send(player, "Notice", `Descarregou {placed} alien(s) nas câmaras.`)
		NetServer.Send(player, "BackpackLeftovers", {})
	end
end

local function isAtOwnPanel(player: Player): boolean
	local base = BaseService:GetBase(player)
	local panel = base and base:FindFirstChild("UnloadPanel")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not panel or not panel:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - panel.Position).Magnitude <= BackpackConfig.ManageDistance
end

-- Confere o lugar do jogador antes de mexer na mochila; longe do painel, a janela fecha.
local function canManage(player: Player): boolean
	if isAtOwnPanel(player) then
		return true
	end
	NetServer.Send(player, "Notice", "Volte ao Painel de Descarga (laranja) da sua base.")
	NetServer.Send(player, "BackpackLeftovers", {})
	return false
end

local function onSell(player: Player, ...: any)
	local alienId = (...) :: string
	if not canManage(player) or not table.find(AlienService:GetBackpack(player), alienId) then
		return
	end
	local value = AlienService:Sell(player, alienId)
	if value then
		NetServer.Send(player, "Notice", `Vendido por {Format.Number(value)} Gosma.`)
	end
	sendLeftovers(player)
end

local function onSwap(player: Player, ...: any)
	local backpackId, chamberId = ...
	if not canManage(player) then
		return
	end
	local value = AlienService:SwapWithChamber(player, backpackId :: string, chamberId :: string)
	if value then
		NetServer.Send(player, "Notice", `Trocado! O antigo rendeu {Format.Number(value)} Gosma.`)
	end
	sendLeftovers(player)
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
	CollectionService:AddTag(prompt, "OwnerPrompt")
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
	NetServer.On("BackpackSell", onSell)
	NetServer.On("BackpackSwap", onSwap)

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
