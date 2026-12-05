--!strict
-- Mochila de Contenção: a mochila nas costas do jogador (modelo escolhido na aparência) e Painel de Descarga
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
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local LoadoutService = require(script.Parent.LoadoutService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local VISUAL_NAME = "BackpackVisual"

local BackpackService = {}

local function waitForTorso(character: Model): BasePart?
	for _ = 1, 50 do
		local torso = Gear.TorsoOf(character)
		if torso or character.Parent == nil then
			return torso
		end
		task.wait(0.1)
	end
	return nil
end

-- A mochila escolhida na aparência, com uma bolinha por alien dentro (na cor da raridade).
local function refreshVisual(player: Player)
	local character = player.Character
	local data = DataService:GetData(player)
	if not character or not data then
		return
	end
	local torso = waitForTorso(character)
	if not torso or player.Character ~= character then
		return
	end
	local old = character:FindFirstChild(VISUAL_NAME)
	if old then
		old:Destroy()
	end

	local balls: { Color3 } = {}
	for _, alienId in data.Backpack do
		local record = data.Aliens[alienId]
		if record then
			table.insert(balls, Color3.fromHex(Rarities.ById[Species.ById[record.Species].Rarity].Color))
		end
	end
	local origin = Gear.PackOrigin(torso)
	local capacity = AlienService:GetBackpackCapacity(player)
	local model = Gear.Pack(data.Loadout.Pack, data.Loadout.PackColor, origin, balls, capacity)
	model.Name = VISUAL_NAME
	Gear.Weld(model, torso, origin)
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
	LoadoutService.Changed:Connect(function(player)
		task.spawn(refreshVisual, player)
	end)
	DataService.ProfileLoaded:Connect(function(player)
		task.spawn(refreshVisual, player)
	end)
end

function BackpackService:Start()
	NetServer.On("BackpackSell", onSell)
	NetServer.On("BackpackSwap", onSwap)

	-- Os acessórios chegam depois do corpo: cada um é conferido ao entrar.
	local function watchBack(character: Model)
		character.ChildAdded:Connect(Gear.HideBackAccessory)
		for _, item in character:GetChildren() do
			Gear.HideBackAccessory(item)
		end
	end

	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchBack(character)
			refreshVisual(player)
		end)
		if player.Character then
			watchBack(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return BackpackService
