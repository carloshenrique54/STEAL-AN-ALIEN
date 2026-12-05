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
local Widgets = require(script.Parent.Parent.UI.Widgets)
local SettingsController = require(script.Parent.SettingsController)
local WardrobeController = require(script.Parent.WardrobeController)

local Colors = Widgets.Colors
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

local function outline(parent: Instance, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Panel
	stroke.Thickness = thickness
	stroke.Parent = parent
end

local function menuButton(parent: Instance, name: string, color: Color3, size: number): TextButton
	local new = Widgets.Button(parent, name, "", color)
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.TextSize = size
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Colors.Panel
	stroke.Thickness = 3
	stroke.Parent = new
	return new
end

local function title(
	parent: Instance,
	content: string,
	y: number,
	height: number,
	size: number,
	color: Color3
)
	local new = Widgets.FitLabel(parent, content, size, color)
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.Position = UDim2.fromScale(0.5, y)
	new.Size = UDim2.fromScale(0.9, height)
	new.TextXAlignment = Enum.TextXAlignment.Center
	new.TextTruncate = Enum.TextTruncate.None
	outline(new, 3)
end

type Menu = {
	Gui: ScreenGui,
	Play: TextButton,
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
	shade.BackgroundColor3 = Colors.Panel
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

	title(content, Config.Title, 0.24, 0.2, 84, Colors.Yellow)
	title(content, "A Queda da Nave-Mãe", 0.38, 0.07, 26, Colors.Cyan)

	local play = menuButton(content, "Play", Colors.Green, 30)
	play.Position = UDim2.fromScale(0.5, 0.58)
	play.Size = UDim2.fromOffset(280, 64)

	local function small(name: string, label: string, offset: number): TextButton
		local new = menuButton(content, name, Colors.Cyan, 16)
		new.Position = UDim2.new(0.5, offset, 0.58, 70)
		new.Size = UDim2.fromOffset(160, 44)
		new.Text = label
		return new
	end
	local wardrobe = small("Wardrobe", "APARÊNCIA", -170)
	local story = small("Story", "HISTÓRIA", 0)
	local settings = small("Settings", "CONFIGURAÇÕES", 170)

	gui.Parent = playerGui
	return { Gui = gui, Play = play, Wardrobe = wardrobe, Story = story, Settings = settings }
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
		menu.Play.Text = if loaded then "JOGAR" else "CARREGANDO..."
		menu.Play.BackgroundColor3 = if loaded then Colors.Green else Colors.Disabled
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

	menu.Play.Activated:Connect(function()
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
