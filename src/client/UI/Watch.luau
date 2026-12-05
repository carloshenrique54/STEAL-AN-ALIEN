--!strict
-- O menu do jogo: a tela do relógio, à direita, no desenho da carta, com a borda do holograma na
-- cor do relógio, abas no alto e o BIP numa dica amarela no rodapé. Cada controller põe a sua aba; a pose, a
-- câmera e o feixe são do WatchController. O personagem fica visível à esquerda, por isso o véu
-- daqui não escurece.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Modal = require(script.Parent.Modal)
local Plate = require(script.Parent.Plate)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

-- Onde a tela começa, em fração da largura; o personagem aparece antes disso.
local LEFT = 0.32
local MAX_SIZE = Vector2.new(620, 440)
local TOP = 66
local FOOTER = 58
-- Quantas abas dividem a linha, e a largura máxima de cada uma.
local TAB_COUNT = 3
local TAB_WIDTH = 140
local TAB_GAP = 6
-- A aba que o menu abre da primeira vez.
local HOME = "Catalog"
local SWEEP_SECONDS = 0.4

export type View = {
	-- Chamado cada vez que a aba aparece.
	Opened: (() -> ())?,
	-- A fala do BIP no rodapé.
	Bip: () -> string,
}

export type Tab = {
	Id: string,
	Label: string,
	Order: number,
	Build: (content: Frame) -> View,
}

type Entry = { Tab: Tab, Button: Kit.Button, Content: Frame?, View: View? }

local entries: { [string]: Entry } = {}
local listeners: { (open: boolean) -> () } = {}
local current: string? = nil

local Watch = {}

Watch.Left = LEFT

-- A cor do holograma segue a do relógio escolhido.
function Watch.Accent(): Color3
	return Gear.WatchGlow(Players.LocalPlayer:GetAttribute("GearWatchColor"))
end

local built: {
	Modal: Modal.Modal,
	Panel: Frame,
	Tabs: Frame,
	Body: Frame,
	Line: TextLabel,
	Overlay: Frame,
	-- Repinta o que leva a cor do relógio.
	Tint: (accent: Color3) -> (),
}? =
	nil

local function build()
	if built then
		return built
	end
	local modal = Modal.new("WatchHud", Players.LocalPlayer:WaitForChild("PlayerGui"), function(gui)
		local veil = gui:FindFirstChild("Veil")
		if veil and veil:IsA("GuiObject") then
			veil.BackgroundTransparency = 1
		end
	end)

	local panel = Kit.Panel(modal.Gui, "Hologram", Plate.Background, Theme.Radius.Large)
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.fromScale(LEFT, 0.5)
	panel.Size = UDim2.new(1 - LEFT, -8, 1, -12)
	panel.ClipsDescendants = true
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = MAX_SIZE
	limit.Parent = panel

	-- Segura os toques dentro da tela.
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.AutoButtonColor = false
	catcher.Selectable = false
	catcher.Text = ""
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 0
	catcher.Parent = panel

	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.BackgroundTransparency = 1
	glow.Position = UDim2.fromOffset(5, 5)
	glow.Size = UDim2.new(1, -10, 1, -10)
	Kit.Corner(glow, Theme.Radius.Large)
	local stroke = Kit.Outline(glow, Theme.Stroke.Thin)
	glow.Parent = panel

	local backdrop: GuiObject? = nil
	local painted: Color3? = nil
	local function tint(accent: Color3)
		if painted == accent then
			return
		end
		painted = accent
		if backdrop then
			backdrop:Destroy()
		end
		local new = Plate.Backdrop(panel, accent)
		new.ZIndex = 0
		backdrop = new
		stroke.Color = accent
	end
	tint(Watch.Accent())

	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(12, 12)
	tabs.Size = UDim2.new(1, -(Modal.CloseSize + 32), 0, Modal.CloseSize)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, TAB_GAP)
	list.Parent = tabs
	tabs.Parent = panel

	local close = Kit.Button(panel, "Close", Colors.Danger, Theme.Radius.Small)
	close.Root.AnchorPoint = Vector2.new(1, 0)
	close.Root.Position = UDim2.new(1, -12, 0, 12)
	close.Root.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	local cross = Icons.new(close.Face, "Close", UDim2.fromOffset(24, 24))
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	close.Root.Activated:Connect(modal.Close)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(12, TOP)
	body.Size = UDim2.new(1, -24, 1, -(TOP + FOOTER))
	body.Parent = panel

	local line = Plate.Tip(panel, FOOTER - 14)

	-- Por cima de tudo: a carta aberta a partir de uma aba.
	local overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.BackgroundTransparency = 1
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 5
	overlay.Parent = modal.Gui

	modal.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not modal.Gui.Enabled then
			overlay:ClearAllChildren()
		end
		for _, listener in listeners do
			listener(modal.Gui.Enabled)
		end
	end)

	local new = {
		Modal = modal,
		Panel = panel,
		Tabs = tabs,
		Body = body,
		Line = line,
		Overlay = overlay,
		Tint = tint,
	}
	built = new
	return new
end

-- A linha de leitura que desce quando o holograma liga.
local function sweep(panel: Frame)
	if Accessibility.ReducedMotion() then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = panel
	local grow = TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 })
	grow:Play()
	grow.Completed:Connect(function()
		scale:Destroy()
	end)

	local bar = Instance.new("Frame")
	bar.Name = "Sweep"
	bar.BackgroundColor3 = Watch.Accent()
	bar.BackgroundTransparency = 0.35
	bar.BorderSizePixel = 0
	bar.Size = UDim2.new(1, 0, 0, 10)
	bar.ZIndex = 4
	bar.Parent = panel
	local run = TweenService:Create(bar, TweenInfo.new(SWEEP_SECONDS), {
		Position = UDim2.fromScale(0, 1),
		BackgroundTransparency = 0.9,
	})
	run:Play()
	run.Completed:Connect(function()
		bar:Destroy()
	end)
end

function Watch.Say(text: string)
	build().Line.Text = text
end

local function show(id: string)
	local screen = build()
	local entry = entries[id]
	if not entry then
		return
	end
	current = id
	for other, item in entries do
		local chosen = other == id
		item.Button.Face.BackgroundColor3 = if chosen then Watch.Accent() else Plate.Slot
		local label = item.Button.Face:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.TextColor3 = if chosen then Colors.Text else Colors.Light
		end
		if item.Content then
			item.Content.Visible = other == id
		end
	end
	if not entry.Content then
		local content = Instance.new("Frame")
		content.Name = id
		content.BackgroundTransparency = 1
		content.Size = UDim2.fromScale(1, 1)
		content.Parent = screen.Body
		entry.Content = content
		entry.View = entry.Tab.Build(content)
	end
	local view = entry.View :: View
	screen.Line.Text = view.Bip()
	if view.Opened then
		view.Opened()
	end
end

function Watch.Add(tab: Tab)
	local screen = build()
	local button = Kit.Button(screen.Tabs, tab.Id, Plate.Slot, Theme.Radius.Small)
	button.Root.LayoutOrder = tab.Order
	button.Root.Size = UDim2.new(1 / TAB_COUNT, -TAB_GAP, 0, Modal.CloseSize)
	local widest = Instance.new("UISizeConstraint")
	widest.MaxSize = Vector2.new(TAB_WIDTH, Modal.CloseSize)
	widest.Parent = button.Root
	local label = Plate.Words(button.Face, "Label", tab.Label, Theme.TextSize.Small, Colors.Light)
	label.Position = UDim2.fromOffset(3, 0)
	label.Size = UDim2.new(1, -6, 1, 0)
	entries[tab.Id] = { Tab = tab, Button = button }
	button.Root.Activated:Connect(function()
		show(tab.Id)
	end)
end

function Watch.IsOpen(): boolean
	return built ~= nil and built.Modal.Gui.Enabled
end

function Watch.Open(id: string)
	local screen = build()
	local wasOpen = screen.Modal.Gui.Enabled
	screen.Modal.Open()
	if not screen.Modal.Gui.Enabled then
		return
	end
	screen.Tint(Watch.Accent())
	show(id)
	if not wasOpen then
		sweep(screen.Panel)
	end
end

-- A tecla da aba que já está aberta fecha o relógio. Sem aba (o botão do relógio), abre na
-- última usada ou fecha.
function Watch.Toggle(id: string?)
	if Watch.IsOpen() and (id == nil or current == id) then
		Watch.Close()
	else
		Watch.Open(id or current or HOME)
	end
end

function Watch.Close()
	if built then
		built.Modal.Close()
	end
end

-- Onde pôr o que abre por cima do holograma.
function Watch.Overlay(): Frame
	return build().Overlay
end

-- Retângulo do holograma na tela, para o feixe.
function Watch.Area(): (Vector2, Vector2)
	local panel = build().Panel
	return panel.AbsolutePosition, panel.AbsoluteSize
end

function Watch.Observe(listener: (open: boolean) -> ())
	table.insert(listeners, listener)
end

return Watch
