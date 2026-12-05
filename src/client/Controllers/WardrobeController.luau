--!strict
-- Tela de aparência, no desenho da carta, como a criação de um personagem: prévia do avatar de um
-- lado; ferramenta ou mochila, modelo e cor do outro. Abre antes do primeiro jogo, pelo menu ou
-- pelo Laboratório. Só manda a escolha (LoadoutSet); o servidor valida e grava.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local Takeover = require(script.Parent.Parent.Intro.Takeover)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local GearPreview = require(script.Parent.Parent.UI.GearPreview)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Modal = require(script.Parent.Parent.UI.Modal)
local Plate = require(script.Parent.Parent.UI.Plate)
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
	}
	local tab: GearPreview.View = "Tool"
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

	local toolTab = Window.Action(tabs, "ToolTab", "FERRAMENTA", Colors.Accent)
	share(toolTab.Root, 1, 2, Modal.CloseSize)
	local packTab = Window.Action(tabs, "PackTab", "MOCHILA", Colors.Accent)
	share(packTab.Root, 2, 2, Modal.CloseSize)

	local render: () -> ()

	local function option(
		index: number,
		count: number,
		id: string,
		title: string,
		icon: string,
		tint: Color3?
	)
		local chosen = (if tab == "Tool" then draft.Tool else draft.Pack) == id
		local button =
			Kit.Button(options, id, if chosen then Colors.Accent else Colors.Light, Theme.Radius.Small)
		share(button.Root, index, count, OPTION_HEIGHT)
		local drawing = Icons.new(button.Face, icon, UDim2.fromOffset(34, 34), tint)
		drawing.AnchorPoint = Vector2.new(0.5, 0)
		drawing.Position = UDim2.new(0.5, 0, 0, 4)
		local label = Kit.Label(button.Face, "Label", title, Theme.TextSize.Small, Colors.Text)
		label.Position = UDim2.new(0, 2, 1, -22)
		label.Size = UDim2.new(1, -4, 0, 20)
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = Theme.TextSize.Small
		limit.Parent = label
		button.Root.Activated:Connect(function()
			if tab == "Tool" then
				draft.Tool = id
			else
				draft.Pack = id
			end
			render()
		end)
	end

	function render()
		toolTab.Paint("FERRAMENTA", Colors.Accent, tab == "Tool")
		packTab.Paint("MOCHILA", Colors.Accent, tab == "Pack")
		options:ClearAllChildren()
		local colorId = if tab == "Tool" then draft.ToolColor else draft.PackColor
		if tab == "Tool" then
			for index, tool in Loadout.Tools do
				option(index, #Loadout.Tools, tool.Id, tool.DisplayName, tool.Icon, nil)
			end
			pitch.Text = Loadout.ToolById[draft.Tool].Pitch
		else
			local tint = Color3.fromHex(Loadout.ColorById[draft.PackColor].Hex)
			for index, pack in Loadout.Packs do
				option(index, #Loadout.Packs, pack.Id, pack.DisplayName, "Backpack", tint)
			end
			pitch.Text = Loadout.PackById[draft.Pack].Pitch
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
			if tab == "Tool" then
				draft.ToolColor = color.Id
			else
				draft.PackColor = color.Id
			end
			render()
		end)
	end

	local function look(to: GearPreview.View)
		tab = to
		preview.Look(to)
		render()
	end
	toolTab.Root.Activated:Connect(function()
		look("Tool")
	end)
	packTab.Root.Activated:Connect(function()
		look("Pack")
	end)
	panel.Close.Activated:Connect(modal.Close)
	confirm.Root.Activated:Connect(function()
		confirmed = true
		NetClient.Send("LoadoutSet", draft.Tool, draft.ToolColor, draft.Pack, draft.PackColor)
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
			modal.Open()
			look("Tool")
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
