--!strict
-- Laboratório, aberto no computador da base, no desenho da carta: a base, o equipamento e as
-- credenciais, cada um com a sua figura, o nível em pontinhos, o que muda e o botão. No topo, a
-- camiseta abre a Aparência. Quem melhora é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Backpack = require(ReplicatedStorage.Shared.Config.Backpack)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Detector = require(ReplicatedStorage.Shared.Config.Detector)
local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local Config = require(ReplicatedStorage.Shared.Config.Lab)
local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local BaseProgress = require(ReplicatedStorage.Shared.Logic.BaseProgress)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local WardrobeController = require(script.Parent.WardrobeController)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Modal = require(script.Parent.Parent.UI.Modal)
local Plate = require(script.Parent.Parent.UI.Plate)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ROW_HEIGHT = 78
local ART = 64
local TEXT_X = ART + 18
local ACTION_WIDTH = 118
local SECTION_HEIGHT = 18
local PIP = 9
-- Ordem das partes da lista.
local EQUIPMENT_ORDER = 10
local CREDENTIAL_ORDER = 100
-- Ângulos das figuras que não ficam de frente: a ferramenta de lado e a mochila por trás.
local TOOL_YAW = -72
local PACK_YAW = 158

local player = Players.LocalPlayer

local LabController = {}

-- Fala do BIP no pé da janela.
local say: (line: string) -> () = function(_line: string) end

local function saved(attribute: string, fallback: string): string
	local value = player:GetAttribute(attribute)
	return if type(value) == "string" then value else fallback
end

-- O que um equipamento faz num nível: nome do efeito, valor e unidade.
local function effect(kindId: string, level: number): (string, string, string)
	local function at(values: { number }): string
		return (string.gsub(tostring(values[math.min(level, #values)]), "%.", ","))
	end
	if kindId == "Harpoon" then
		return "Força do puxão", `×{at(Harpoon.PowerByLevel)}`, ""
	elseif kindId == "Detector" then
		return "Alcance", at(Detector.RangeByLevel), " studs"
	elseif kindId == "DoorLock" then
		return "Trava", at(Security.Door.LockSecondsByLevel), " s"
	elseif kindId == "SealedChamber" then
		return "Selos", at(Security.Seal.SlotsByLevel), ""
	end
	return "Capacidade", at(Backpack.CapacityByLevel), " aliens"
end

local function baseTop(): number
	local top = 0
	for _, level in BaseLevels.List do
		if level.InMVP then
			top = math.max(top, level.Level)
		end
	end
	return top
end

local function baseLevel(): number
	return math.clamp(Window.Number(player, "BaseLevel", 1), 1, BaseLevels.Max)
end

-- A credencial que esta zona exige antes, se ainda falta.
local function missing(zone: Zones.Zone): Zones.Zone?
	local required = if zone.Requires then Zones.ById[zone.Requires] else nil
	if required and player:GetAttribute(`Credential_{required.Id}`) ~= true then
		return required
	end
	return nil
end

-- Quantas compras desta janela cabem na Gosma de agora.
local function affordable(): number
	local gosma = Window.Number(player, "Gosma", 0)
	local count = 0
	local function add(cost: number?)
		if cost and gosma >= cost then
			count += 1
		end
	end
	local nextBase = BaseProgress.Next(BaseLevels.List, baseLevel())
	add(if nextBase then nextBase.Cost else nil)
	for _, kind in Upgrades.List do
		add(UpgradeLogic.NextCost(kind.Costs, Window.Number(player, `Upgrade_{kind.Id}`, 1)))
	end
	for _, zone in Zones.List do
		if
			zone.CredentialCost
			and player:GetAttribute(`Credential_{zone.Id}`) ~= true
			and not missing(zone)
		then
			add(zone.CredentialCost)
		end
	end
	return count
end

local function greeting(): string
	local count = affordable()
	if count == 0 then
		return "Junte mais Gosma para a próxima melhoria, chefe."
	elseif count == 1 then
		return "Dá para fazer 1 melhoria agora, chefe."
	end
	return `Dá para fazer {count} melhorias agora, chefe.`
end

local function section(list: Instance, order: number, title: string)
	local label = Kit.Label(list, `Section{order}`, title, Theme.TextSize.Small, Colors.Accent)
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, SECTION_HEIGHT)
	label.TextXAlignment = Enum.TextXAlignment.Left
end

type Row = {
	Title: TextLabel,
	Detail: TextLabel,
	Buy: Window.Action,
	-- Pinta `level` de `top` pontinhos.
	Pips: (level: number, top: number) -> (),
	Picture: (model: Model, yaw: number?) -> (),
	-- Resposta à compra confirmada pelo servidor.
	Bought: (line: string) -> (),
}

local function row(list: Instance, name: string, order: number, color: Color3): Row
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	Plate.Paint(card, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
	card.Parent = list

	local art = Plate.Art(card, "Art", color:Lerp(Plate.Background, 0.5), 10)
	art.Position = UDim2.fromOffset(7, (ROW_HEIGHT - ART) / 2)
	art.Size = UDim2.fromOffset(ART, ART)

	local function words(id: string, y: number, height: number, size: number, tint: Color3): TextLabel
		local label = Plate.Words(card, id, "", size, tint)
		label.Position = UDim2.fromOffset(TEXT_X, y)
		label.Size = UDim2.new(1, -(TEXT_X + ACTION_WIDTH + 14), 0, height)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	local title = words("Title", 6, 20, Theme.TextSize.Body, Colors.Light)
	local detail = words("Detail", 28, 28, Theme.TextSize.Small, Plate.Soft)

	local pips = Plate.Box(card, "Pips", TEXT_X, ROW_HEIGHT - 17, 100, PIP)

	local buy = Window.Action(card, "Buy", "", Colors.Warning)
	Window.AtRight(buy, 7, ACTION_WIDTH)

	local picture: ViewportFrame? = nil
	return {
		Title = title,
		Detail = detail,
		Buy = buy,
		Pips = function(level: number, top: number)
			pips:ClearAllChildren()
			for index = 1, top do
				local dot = Plate.Box(pips, `Pip{index}`, (index - 1) * (PIP + 5), 0, PIP, PIP)
				Plate.Paint(dot, if index <= level then Colors.Accent else Plate.Slot, PIP, nil, 1)
			end
		end,
		Picture = function(model: Model, yaw: number?)
			if picture then
				picture:Destroy()
			end
			picture = Portrait.model(art, model, yaw)
		end,
		Bought = function(line: string)
			say(line)
			if Accessibility.ReducedMotion() then
				return
			end
			local scale = Instance.new("UIScale")
			scale.Scale = 1.25
			scale.Parent = art
			local settle =
				TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 })
			settle:Play()
			settle.Completed:Connect(function()
				scale:Destroy()
			end)
		end,
	}
end

-- Pinta o botão de uma melhoria: preço, quanto falta ou "no máximo".
local function paintUpgrade(buy: Window.Action, cost: number?)
	if not cost then
		buy.Paint("NO MÁXIMO", Colors.Warning, false)
		return
	end
	local enabled, text = Window.Price("MELHORAR", cost, Window.Number(player, "Gosma", 0))
	buy.Paint(text, Colors.Warning, enabled)
end

local function baseRow(list: Instance)
	local item = row(list, "Base", 1, Color3.fromHex("#00E5FF"))
	item.Picture(Gear.Figure("Base", CFrame.identity))
	local shown: number? = nil
	Window.Watch(player, { "BaseLevel", "Gosma" }, function()
		local level = baseLevel()
		local current = BaseLevels.List[level]
		local nextOne = BaseProgress.Next(BaseLevels.List, level)
		item.Title.Text = current.Name
		item.Detail.Text = if nextOne
			then `{current.Chambers} → {nextOne.Chambers} câmaras`
			else `{current.Chambers} câmaras`
		item.Pips(level, math.max(baseTop(), level))
		paintUpgrade(item.Buy, if nextOne then nextOne.Cost else nil)
		if shown and level > shown then
			item.Bought("Base ampliada, chefe! Mais câmaras para a coleção.")
		end
		shown = level
	end)
	item.Buy.Root.Activated:Connect(function()
		NetClient.Send("BaseUpgrade")
	end)
end

-- O modelo da melhoria: a ferramenta e a mochila são as do jogador.
local function figureOf(kindId: string): (Model, number?)
	if kindId == "Harpoon" then
		local tool = saved("GearTool", Loadout.Default.Tool)
		local color = saved("GearToolColor", Loadout.Default.ToolColor)
		return Gear.Tool(tool, color, CFrame.identity), TOOL_YAW
	elseif kindId == "Backpack" then
		local pack = saved("GearPack", Loadout.Default.Pack)
		local color = saved("GearPackColor", Loadout.Default.PackColor)
		local balls = { Color3.fromHex(Rarities.List[1].Color), Color3.fromHex(Rarities.List[3].Color) }
		return Gear.Pack(pack, color, CFrame.identity, balls, Backpack.CapacityByLevel[1]), PACK_YAW
	end
	return Gear.Figure(kindId, CFrame.identity), nil
end

local function upgradeRow(list: Instance, kind: Upgrades.Kind)
	local item = row(list, kind.Id, EQUIPMENT_ORDER + kind.Order, Colors.Accent)
	item.Title.Text = kind.DisplayName
	local function draw()
		item.Picture(figureOf(kind.Id))
	end
	if kind.Id == "Harpoon" or kind.Id == "Backpack" then
		for _, name in { "GearTool", "GearToolColor", "GearPack", "GearPackColor" } do
			player:GetAttributeChangedSignal(name):Connect(draw)
		end
	end
	draw()

	local attribute = `Upgrade_{kind.Id}`
	local shown: number? = nil
	Window.Watch(player, { attribute, "Gosma" }, function()
		local level = Window.Number(player, attribute, 1)
		local top = UpgradeLogic.MaxLevel(kind.Costs)
		local name, value, unit = effect(kind.Id, level)
		if level < top then
			local _, upcoming = effect(kind.Id, level + 1)
			value ..= ` → {upcoming}`
		end
		item.Detail.Text = `{name} {value}{unit}`
		item.Pips(level, top)
		paintUpgrade(item.Buy, UpgradeLogic.NextCost(kind.Costs, level))
		if shown and level > shown then
			item.Bought(`{kind.DisplayName} no nível {level}, chefe!`)
		end
		shown = level
	end)
	item.Buy.Root.Activated:Connect(function()
		NetClient.Send("UpgradeBuy", kind.Id)
	end)
end

local function credentialRow(list: Instance, zone: Zones.Zone, order: number)
	local color = Color3.fromHex(zone.FenceColor or "#FFFFFF")
	local item = row(list, `Credential{zone.Id}`, order, color)
	item.Picture(Gear.Figure("Credential", CFrame.identity, color))
	item.Title.Text = zone.CredentialName or zone.DisplayName
	item.Detail.Text = `{zone.DisplayName} · até {Rarities.ById[zone.MaxRarity].DisplayName}`

	local attribute = `Credential_{zone.Id}`
	local attributes = { attribute, "Gosma" }
	if zone.Requires then
		table.insert(attributes, `Credential_{zone.Requires}`)
	end
	local shown: boolean? = nil
	Window.Watch(player, attributes, function()
		local owned = player:GetAttribute(attribute) == true
		local required = missing(zone)
		if owned then
			item.Buy.Paint("LIBERADA", Colors.Positive, true)
		elseif required then
			-- "Credencial Azul" vira "AZUL": o nome inteiro não cabe no botão.
			local short = string.gsub(required.CredentialName or required.DisplayName, "^Credencial ", "")
			item.Buy.Paint(`REQUER A\n{Format.Upper(short)}`, Colors.Warning, false)
		else
			local enabled, text =
				Window.Price("LIBERAR", zone.CredentialCost :: number, Window.Number(player, "Gosma", 0))
			item.Buy.Paint(text, Colors.Warning, enabled)
		end
		if shown == false and owned then
			item.Bought(`{zone.DisplayName} liberado, chefe!`)
		end
		shown = owned
	end)
	item.Buy.Root.Activated:Connect(function()
		NetClient.Send("CredentialBuy", zone.Id)
	end)
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

function LabController:Start()
	local modal = Modal.new("LabWindow", player:WaitForChild("PlayerGui"))
	-- Em telas baixas (celular) a janela ocupa a altura toda e a lista rola.
	local panel = Plate.Window(modal.Gui, {
		Name = "LabPanel",
		Title = "LABORATÓRIO",
		Icon = "Flask",
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = Vector2.new(500, 460),
		Accent = Colors.Accent,
		Tip = true,
	})
	panel.Close.Activated:Connect(modal.Close)
	-- Sobra o lugar da camiseta antes do fechar.
	panel.Header.Size = UDim2.new(1, -(Modal.CloseSize * 2 + 36), 0, panel.Header.Size.Y.Offset)
	say = panel.Say

	local list = Window.List(panel.Body, 0, 0)
	list.Position = UDim2.fromOffset(0, 0)
	list.Size = UDim2.fromScale(1, 1)
	list.ScrollBarImageColor3 = Plate.Soft

	section(list, 0, "BASE")
	baseRow(list)
	section(list, EQUIPMENT_ORDER, "EQUIPAMENTO")
	for _, kind in Upgrades.List do
		upgradeRow(list, kind)
	end
	section(list, CREDENTIAL_ORDER, "CREDENCIAIS")
	for index, zone in Zones.List do
		if zone.CredentialCost then
			credentialRow(list, zone, CREDENTIAL_ORDER + index)
		end
	end

	-- A aparência (ferramenta, mochila e cores) fica ao lado do fechar.
	local shirt = Kit.Button(panel.Root, "Wardrobe", Colors.Surface, Theme.Radius.Small)
	shirt.Root.AnchorPoint = Vector2.new(1, 0)
	shirt.Root.Position = UDim2.new(1, -(Modal.CloseSize + 16), 0, 10)
	shirt.Root.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	local drawing = Icons.new(shirt.Face, "Shirt", UDim2.fromOffset(28, 28))
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	shirt.Root.Activated:Connect(function()
		modal.Close()
		WardrobeController.Open()
	end)

	modal.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if modal.Gui.Enabled then
			say(greeting())
		end
	end)

	-- Quem abre é o computador da base; saiu de perto dele, a janela some.
	local openedAt: Vector3? = nil
	NetClient.On("LabOpen", function()
		openedAt = rootPosition()
		modal.Open()
	end)
	RunService.Heartbeat:Connect(function()
		if not modal.Gui.Enabled then
			return
		end
		local from, now = openedAt, rootPosition()
		if from and now and (now - from).Magnitude > Config.CloseDistance then
			modal.Close()
		end
	end)
end

return LabController
