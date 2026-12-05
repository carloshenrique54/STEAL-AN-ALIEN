--!strict
-- Menu inicial (docs/HISTORIA.md): título, câmera girando sobre o mapa, JOGAR, APARÊNCIA,
-- HISTÓRIA e CONFIGURAÇÕES.
-- Aparece uma vez por sessão. Quem ainda não escolheu a aparência passa por ela antes de jogar.
-- Na primeira vez, JOGAR passa pela abertura antes do jogo; o servidor fica sabendo por
-- IntroFinished (que encerra a proteção contra roubo do menu).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Curtain = require(script.Parent.Parent.Intro.Curtain)
local Cutscene = require(script.Parent.Parent.Intro.Cutscene)
local Takeover = require(script.Parent.Parent.Intro.Takeover)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local IntroState = require(script.Parent.Parent.State.Intro)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Logo = require(script.Parent.Parent.UI.Logo)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)
local SettingsController = require(script.Parent.SettingsController)
local WardrobeController = require(script.Parent.WardrobeController)

local Colors = Theme.Colors
-- Medidas da coluna do menu. O que fica abaixo da logo cabe num celular deitado.
local GAP = 10
local MARGIN = 8
local SUBTITLE = 30
local PLAY = 68
local SMALL = 52
local SMALL_WIDTHS = { 164, 150, 198 }
local SMALL_ROW = SMALL_WIDTHS[1] + SMALL_WIDTHS[2] + SMALL_WIDTHS[3] + GAP * 2
local BELOW = GAP * 3 + SUBTITLE + PLAY + SMALL
local LOGO_MAX = 270
-- A logo usa esta parte da altura que sobra, para as luzes terem folga em volta.
local LOGO_ROOM = 0.86
local ORBIT_STEP = "MenuCamera"
local ORBIT_RADIUS = 590
local ORBIT_HEIGHT = 300
local ORBIT_TURN_SECONDS = 120

local MenuController = {}

-- Câmera dando a volta no mapa, devagar. A função devolvida para o giro.
local function orbit(): () -> ()
	local started = os.clock()
	RunService:BindToRenderStep(ORBIT_STEP, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		-- Com menos movimento a vista do mapa fica parada.
		local elapsed = if Accessibility.ReducedMotion() then 0 else os.clock() - started
		local angle = elapsed / ORBIT_TURN_SECONDS * 2 * math.pi
		local from = Vector3.new(math.cos(angle) * ORBIT_RADIUS, ORBIT_HEIGHT, math.sin(angle) * ORBIT_RADIUS)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(from, Vector3.zero)
	end)
	return function()
		RunService:UnbindFromRenderStep(ORBIT_STEP)
	end
end

-- Devolve a câmera ao boneco, atrás dele e olhando para onde ele olha.
local function followCharacter(player: Player)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	camera.CameraSubject = humanoid
	local focus = root.Position + Vector3.new(0, 2, 0)
	camera.CFrame = CFrame.lookAt(focus - root.CFrame.LookVector * 10 + Vector3.new(0, 4, 0), focus)
end

-- Um botão do menu: ícone (opcional) e palavra, juntos no meio da face.
local function menuButton(
	parent: Instance,
	name: string,
	color: Color3,
	icon: string?,
	word: string,
	size: number
): (Kit.Button, TextLabel)
	local button = Kit.Button(parent, name, color, Theme.Radius.Large)
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = button.Face
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = row
	if icon then
		Icons.new(row, icon, UDim2.fromOffset(24, 24)).LayoutOrder = 1
	end
	local label = Kit.Label(row, "Word", word, size, Colors.Text)
	label.LayoutOrder = 2
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	return button, label
end

type Menu = {
	Gui: ScreenGui,
	Play: Kit.Button,
	PlayWord: TextLabel,
	Wardrobe: TextButton,
	Story: TextButton,
	Settings: TextButton,
}

local function build(playerGui: Instance): Menu
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui:SetAttribute(Takeover.Attribute, true)

	-- Botão invisível na tela toda: nenhum clique ou toque vaza para o jogo.
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.AutoButtonColor = false
	shade.Text = ""
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Plate.Background
	shade.BorderSizePixel = 0
	shade.BackgroundTransparency = 0.15
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.9),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	gradient.Parent = shade
	shade.Parent = gui

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = gui

	-- Logo, subtítulo e botões numa coluna no meio da tela; só a logo muda de altura.
	local column = Plate.Box(content, "Column", 0, 0, SMALL_ROW, 0)
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.5, 0.5)

	local logo = Logo.new(column)

	local subtitle = Plate.Box(column, "Subtitle", 0, 0, 260, SUBTITLE)
	subtitle.AnchorPoint = Vector2.new(0.5, 0)
	Plate.Paint(subtitle, Plate.Slot, 10, Colors.Accent, Theme.Stroke.Thin)
	local words = Plate.Words(subtitle, "Words", Config.Subtitle, Theme.TextSize.Title, Colors.Light)
	words.Position = UDim2.fromOffset(8, 2)
	words.Size = UDim2.new(1, -16, 1, -4)

	local play, playWord = menuButton(column, "Play", Colors.Positive, nil, "JOGAR", Theme.TextSize.Number)
	play.Root.AnchorPoint = Vector2.new(0.5, 0)
	play.Root.Size = UDim2.fromOffset(300, PLAY)

	local x = 0
	local function small(name: string, icon: string, word: string, width: number): Kit.Button
		local button = menuButton(column, name, Colors.Accent, icon, word, Theme.TextSize.Body)
		button.Root.Position = UDim2.new(0, x, 1, -SMALL)
		button.Root.Size = UDim2.fromOffset(width, SMALL)
		x += width + GAP
		return button
	end
	local wardrobe = small("Wardrobe", "Shirt", "APARÊNCIA", SMALL_WIDTHS[1])
	local story = small("Story", "Book", "HISTÓRIA", SMALL_WIDTHS[2])
	local settings = small("Settings", "Gear", "CONFIGURAÇÕES", SMALL_WIDTHS[3])
	-- Na frente das luzes da logo.
	local front: { GuiObject } = { subtitle :: GuiObject }
	for _, button in { play, wardrobe, story, settings } do
		table.insert(front, button.Root)
	end
	for _, item in front do
		item.ZIndex = 2
	end

	local function layout()
		local screen = content.AbsoluteSize
		local free = math.min(screen.Y - BELOW - MARGIN * 2, (screen.X - 32) / 2)
		local height = math.clamp(free * LOGO_ROOM, 80, LOGO_MAX)
		column.Size = UDim2.fromOffset(SMALL_ROW, height + BELOW)
		logo.AnchorPoint = Vector2.new(0.5, 0)
		logo.Position = UDim2.fromScale(0.5, 0)
		logo.Size = UDim2.fromOffset(height * 2, height)
		subtitle.Position = UDim2.new(0.5, 0, 0, height + GAP)
		play.Root.Position = UDim2.new(0.5, 0, 0, height + GAP * 2 + SUBTITLE)
	end
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	gui.Parent = playerGui
	layout()
	return {
		Gui = gui,
		Play = play,
		PlayWord = playWord,
		Wardrobe = wardrobe.Root,
		Story = story.Root,
		Settings = settings.Root,
	}
end

function MenuController:Init()
	IntroState.Set(true)
end

function MenuController:Start()
	local player = Players.LocalPlayer
	local release = Takeover.Begin()
	local stopOrbit = orbit()
	local menu = build(player:WaitForChild("PlayerGui"))

	local busy = false

	local function refresh()
		local loaded = player:GetAttribute("IntroSeen") ~= nil
		menu.PlayWord.Text = if loaded then "JOGAR" else "CARREGANDO..."
		menu.Play.Face.BackgroundColor3 = if loaded then Colors.Positive else Colors.SurfaceRaised
	end
	local loading = player:GetAttributeChangedSignal("IntroSeen"):Connect(refresh)
	refresh()

	menu.Settings.Activated:Connect(function()
		if not busy then
			SettingsController.Open()
		end
	end)

	menu.Story.Activated:Connect(function()
		if busy or player:GetAttribute("IntroSeen") == nil then
			return
		end
		busy = true
		Curtain.Close(0.4)
		stopOrbit()
		menu.Gui.Enabled = false
		Cutscene.Play()
		stopOrbit = orbit()
		menu.Gui.Enabled = true
		Curtain.Open(0.5)
		busy = false
	end)

	local function enter()
		local seen = player:GetAttribute("IntroSeen")
		if busy or seen == nil then
			return
		end
		busy = true
		Curtain.Close(0.4)
		stopOrbit()
		menu.Gui.Enabled = false
		-- Na primeira vez a abertura sempre passa, mesmo para quem já a viu pelo botão HISTÓRIA.
		if seen ~= true then
			Cutscene.Play()
		end
		loading:Disconnect()
		menu.Gui:Destroy()
		followCharacter(player)
		release()
		IntroState.Set(false)
		NetClient.Send("IntroFinished")
		Curtain.Open(0.6)
	end

	-- A tela de aparência toma o lugar do menu; `after` recebe se a escolha foi confirmada.
	local function dress(after: ((confirmed: boolean) -> ())?)
		if busy or player:GetAttribute("IntroSeen") == nil then
			return
		end
		busy = true
		menu.Gui.Enabled = false
		WardrobeController.Open(function(confirmed)
			busy = false
			menu.Gui.Enabled = true
			if after then
				after(confirmed)
			end
		end)
	end

	menu.Wardrobe.Activated:Connect(function()
		dress(nil)
	end)

	menu.Play.Root.Activated:Connect(function()
		if player:GetAttribute("GearChosen") == true then
			enter()
			return
		end
		-- Antes de começar o jogo pela primeira vez, o caçador monta o equipamento.
		dress(function(confirmed)
			if confirmed then
				enter()
			end
		end)
	end)
end

return MenuController
