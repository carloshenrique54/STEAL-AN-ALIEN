--!strict
-- Tela de aparência, no desenho da carta, como a criação de um personagem: prévia do avatar de um
-- lado; ferramenta, mochila ou relógio, modelo e cor do outro. Abre antes do primeiro jogo, pelo
-- menu ou pelo Laboratório. Só manda a escolha (LoadoutSet); o servidor valida e grava.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local Takeover = require(script.Parent.Parent.Intro.Takeover)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local GearPreview = require(script.Parent.Parent.UI.GearPreview)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Modal = require(script.Parent.Parent.UI.Modal)
local Plate = require(script.Parent.Parent.UI.Plate)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors

-- Acima do menu, abaixo das Configurações.
local DISPLAY_ORDER = 21
local TITLE_WIDTH = 140
local PREVIEW_SHARE = 0.36
local OPTION_HEIGHT = 70
local SWATCH_HEIGHT = 44
local CONFIRM_HEIGHT = 52
-- Faixa do nome no pé de cada modelo; a figura fica com o resto, sem passar por cima dela.
local NAME_HEIGHT = 18
-- Vira a figura do relógio com a tela (que olha para -X) para a câmera.
local WATCH_YAW = 65

-- As abas: o que cada uma escolhe no rascunho.
local TABS: { { View: GearPreview.View, Title: string, Model: string, Color: string } } = {
	{ View = "Tool", Title = "FERRAMENTA", Model = "Tool", Color = "ToolColor" },
	{ View = "Pack", Title = "MOCHILA", Model = "Pack", Color = "PackColor" },
	{ View = "Watch", Title = "RELÓGIO", Model = "Watch", Color = "WatchColor" },
}

local WardrobeController = {}

type Screen = {
	Open: () -> (),
}

local screen: Screen? = nil
-- Quem pediu a tela e quer saber como ela fechou.
local waiting: ((confirmed: boolean) -> ())? = nil

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2): Frame
	local new = Instance.new("Frame")
	new.Name = name
	new.BackgroundTransparency = 1
	new.Position = position
	new.Size = size
	new.Parent = parent
	return new
end

-- A peça número `index` de `count`, dividindo a largura da linha.
local function share(root: GuiObject, index: number, count: number, height: number)
	root.Position = UDim2.new((index - 1) / count, 2, 0, 0)
	root.Size = UDim2.new(1 / count, -4, 0, height)
end

local function build(): Screen
	local player = Players.LocalPlayer
	local modal = Modal.new("WardrobeHud", player:WaitForChild("PlayerGui"), function(gui)
		gui.DisplayOrder = DISPLAY_ORDER
		gui:SetAttribute(Takeover.Attribute, true)
	end)
	local panel = Plate.Window(modal.Gui, {
		Name = "Window",
		Title = "APARÊNCIA",
		Icon = "Shirt",
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = Vector2.new(760, 440),
		Accent = Theme.Colors.Accent,
		HeaderWidth = TITLE_WIDTH,
		Tip = false,
	})

	local draft: GearPreview.Choice = {
		Tool = Loadout.Default.Tool,
		ToolColor = Loadout.Default.ToolColor,
		Pack = Loadout.Default.Pack,
		PackColor = Loadout.Default.PackColor,
		Watch = Loadout.Default.Watch,
		WatchColor = Loadout.Default.WatchColor,
	}
	local tab = TABS[1]
	local confirmed = false

	local tabs = frame(
		panel.Root,
		"Tabs",
		UDim2.fromOffset(TITLE_WIDTH + 18, 10),
		UDim2.new(1, -(TITLE_WIDTH + Modal.CloseSize + 34), 0, Modal.CloseSize)
	)

	-- A moldura do boneco, na cor da peça que está sendo escolhida.
	local stage = Plate.Art(panel.Body, "Stage", Plate.Sheet, 14)
	stage.Size = UDim2.new(PREVIEW_SHARE, -4, 1, 0)
	local preview = GearPreview.new(stage)
	local tip = Kit.Label(stage, "Tip", "arraste para girar", Theme.TextSize.Tiny, Colors.Light)
	tip.AnchorPoint = Vector2.new(0, 1)
	tip.Position = UDim2.new(0, 0, 1, -2)
	tip.Size = UDim2.new(1, 0, 0, 16)

	local side =
		frame(panel.Body, "Side", UDim2.new(PREVIEW_SHARE, 6, 0, 0), UDim2.new(1 - PREVIEW_SHARE, -6, 1, 0))
	local options = frame(side, "Options", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, OPTION_HEIGHT))
	local pitch = Window.Text(side, "Pitch", "", Theme.TextSize.Small, Plate.Soft)
	pitch.Position = UDim2.fromOffset(4, OPTION_HEIGHT + 4)
	pitch.Size = UDim2.new(1, -8, 0, 16)
	pitch.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = Theme.TextSize.Small
	fit.Parent = pitch

	local swatches =
		frame(side, "Colors", UDim2.fromOffset(0, OPTION_HEIGHT + 26), UDim2.new(1, 0, 0, SWATCH_HEIGHT))
	local checks: { [string]: Frame } = {}

	local confirm = Window.Action(side, "Confirm", "PRONTO!", Colors.Positive)
	confirm.Root.AnchorPoint = Vector2.new(0, 1)
	confirm.Root.Position = UDim2.fromScale(0, 1)
	confirm.Root.Size = UDim2.new(1, 0, 0, CONFIRM_HEIGHT)

	-- O rascunho lido pelo nome do campo da aba.
	local fields = draft :: any

	local tabButtons: { Window.Action } = {}
	for index, entry in TABS do
		local button = Window.Action(tabs, `{entry.View}Tab`, entry.Title, Colors.Accent)
		share(button.Root, index, #TABS, Modal.CloseSize)
		tabButtons[index] = button
	end

	local render: () -> ()

	-- Um modelo para escolher; `draw` põe a figura dele no botão.
	local function option(index: number, count: number, id: string, title: string, draw: (face: Frame) -> ())
		local chosen = fields[tab.Model] == id
		local button =
			Kit.Button(options, id, if chosen then Colors.Accent else Colors.Light, Theme.Radius.Small)
		share(button.Root, index, count, OPTION_HEIGHT)
		draw(button.Face)
		local label = Kit.Label(button.Face, "Label", title, Theme.TextSize.Small, Colors.Text)
		label.Position = UDim2.new(0, 2, 1, -(NAME_HEIGHT + 1))
		label.Size = UDim2.new(1, -4, 0, NAME_HEIGHT)
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = Theme.TextSize.Small
		limit.Parent = label
		button.Root.Activated:Connect(function()
			fields[tab.Model] = id
			render()
		end)
	end

	local function icon(name: string, tint: Color3?): (face: Frame) -> ()
		return function(face: Frame)
			local drawing = Icons.new(face, name, UDim2.fromOffset(34, 34), tint)
			drawing.AnchorPoint = Vector2.new(0.5, 0)
			drawing.Position = UDim2.new(0.5, 0, 0, 4)
		end
	end

	-- Os relógios se distinguem pelo formato: a figura é o próprio modelo, em 3D.
	local function watchFigure(styleId: string): (face: Frame) -> ()
		return function(face: Frame)
			local holder =
				frame(face, "Figure", UDim2.fromOffset(4, 3), UDim2.new(1, -8, 1, -(NAME_HEIGHT + 6)))
			holder.BackgroundTransparency = 0
			holder.BackgroundColor3 = Plate.Slot
			holder.BorderSizePixel = 0
			Kit.Corner(holder, Theme.Radius.Small)
			local model = Gear.Watch(styleId, draft.WatchColor, Vector3.one, CFrame.identity)
			Portrait.model(holder, model, WATCH_YAW)
		end
	end

	function render()
		for index, entry in TABS do
			tabButtons[index].Paint(entry.Title, Colors.Accent, tab == entry)
		end
		options:ClearAllChildren()
		local colorId: string = fields[tab.Color]
		if tab.View == "Tool" then
			for index, tool in Loadout.Tools do
				option(index, #Loadout.Tools, tool.Id, tool.DisplayName, icon(tool.Icon, nil))
			end
			pitch.Text = Loadout.ToolById[draft.Tool].Pitch
		elseif tab.View == "Pack" then
			local tint = Color3.fromHex(Loadout.ColorById[draft.PackColor].Hex)
			for index, pack in Loadout.Packs do
				option(index, #Loadout.Packs, pack.Id, pack.DisplayName, icon("Backpack", tint))
			end
			pitch.Text = Loadout.PackById[draft.Pack].Pitch
		else
			for index, watch in Loadout.Watches do
				option(index, #Loadout.Watches, watch.Id, watch.DisplayName, watchFigure(watch.Id))
			end
			pitch.Text = Loadout.WatchById[draft.Watch].Pitch
		end
		for id, check in checks do
			check.Visible = id == colorId
		end
		Plate.Tint(stage, Color3.fromHex(Loadout.ColorById[colorId].Hex):Lerp(Plate.Background, 0.35))
		preview.Show(draft)
	end

	for index, color in Loadout.Colors do
		local button = Kit.Button(swatches, color.Id, Color3.fromHex(color.Hex), Theme.Radius.Small)
		share(button.Root, index, #Loadout.Colors, SWATCH_HEIGHT)
		local check = Icons.new(button.Face, "Check", UDim2.fromScale(0.7, 0.7))
		check.AnchorPoint = Vector2.new(0.5, 0.5)
		check.Position = UDim2.fromScale(0.5, 0.5)
		checks[color.Id] = check
		button.Root.Activated:Connect(function()
			fields[tab.Color] = color.Id
			render()
		end)
	end

	local function look(to: typeof(TABS[1]))
		tab = to
		preview.Look(to.View)
		render()
	end
	for index, entry in TABS do
		tabButtons[index].Root.Activated:Connect(function()
			look(entry)
		end)
	end
	panel.Close.Activated:Connect(modal.Close)
	confirm.Root.Activated:Connect(function()
		confirmed = true
		NetClient.Send(
			"LoadoutSet",
			draft.Tool,
			draft.ToolColor,
			draft.Pack,
			draft.PackColor,
			draft.Watch,
			draft.WatchColor
		)
		modal.Close()
	end)

	-- Fechada por qualquer caminho (X, fundo, puxão, outra janela): avisa quem pediu.
	modal.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if modal.Gui.Enabled then
			return
		end
		local callback, result = waiting, confirmed
		waiting = nil
		if callback then
			task.spawn(callback, result)
		end
	end)

	local function saved(attribute: string, fallback: string): string
		local value = player:GetAttribute(attribute)
		return if type(value) == "string" then value else fallback
	end

	return {
		Open = function()
			confirmed = false
			draft.Tool = saved("GearTool", Loadout.Default.Tool)
			draft.ToolColor = saved("GearToolColor", Loadout.Default.ToolColor)
			draft.Pack = saved("GearPack", Loadout.Default.Pack)
			draft.PackColor = saved("GearPackColor", Loadout.Default.PackColor)
			draft.Watch = saved("GearWatch", Loadout.Default.Watch)
			draft.WatchColor = saved("GearWatchColor", Loadout.Default.WatchColor)
			modal.Open()
			look(TABS[1])
			-- No meio de um puxão a janela não abre: quem pediu não pode ficar esperando.
			if not modal.Gui.Enabled and waiting then
				local callback = waiting
				waiting = nil
				task.spawn(callback, false)
			end
		end,
	}
end

-- `onClose` recebe true quando o jogador confirmou a escolha.
function WardrobeController.Open(onClose: ((confirmed: boolean) -> ())?)
	local current = screen or build()
	screen = current
	waiting = onClose
	current.Open()
end

return WardrobeController
