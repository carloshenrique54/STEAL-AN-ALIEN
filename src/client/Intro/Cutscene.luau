--!strict
-- A abertura "A Queda da Nave-Mãe" (docs/HISTORIA.md): câmera no motor com atores em blocos
-- (Intro/Props), criados na hora e apagados no fim. Tempos e legendas em Config/Intro. Quem
-- chama já está com a cortina fechada e a recebe fechada de volta.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Map = require(ReplicatedStorage.Shared.Config.Map)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Intro = require(ReplicatedStorage.Shared.Logic.Intro)
local Curtain = require(script.Parent.Curtain)
local Props = require(script.Parent.Props)
local Takeover = require(script.Parent.Takeover)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local IntroState = require(script.Parent.Parent.State.Intro)
local Typing = require(script.Parent.Parent.Effects.Typing)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local PING_ID = "rbxasset://sounds/electronicpingshort.wav"
local SKIP_ACTION = "IntroSkip"
local DUSK_CLOCK = 17.1
local BAR = 0.11
local SKIP_WIDTH = 112
-- Tom das teclas: o BIP digita mais agudo que a narração.
local BIP_PITCH = 1.35
local SKIP_HEIGHT = 44
local IMPACT_AT = 2.6
local SHIP_FROM = Vector3.new(-520, 360, -260)
local LIGHT_OFF = Color3.fromRGB(45, 50, 62)
local ROCK = Color3.fromRGB(150, 108, 72)
-- Quando a legenda de cada quadro aparece (segundos dentro dele).
local CAPTION_AT: { [string]: number } = { Desert = 0.6, Escape = 1.2, Lab = 3.2, Rivals = 1, Chamber = 0.8 }

type Runaway = {
	Species: string,
	Delay: number,
	Travel: number,
	-- Parado bocejando antes de se enterrar.
	Pause: number,
	Angle: number,
	Distance: number,
	Hop: number,
	Hops: number,
}

local RUNAWAYS: { Runaway } = {
	{
		Species = "Zorp",
		Delay = 0.2,
		Travel = 2.4,
		Pause = 2.2,
		Angle = 52,
		Distance = 38,
		Hop = 1.5,
		Hops = 4,
	},
	{ Species = "Ozzo", Delay = 1, Travel = 1.8, Pause = 0, Angle = 14, Distance = 48, Hop = 0.6, Hops = 12 },
	{
		Species = "Glub",
		Delay = 1.8,
		Travel = 2.6,
		Pause = 0.3,
		Angle = 74,
		Distance = 42,
		Hop = 6,
		Hops = 3,
	},
	{
		Species = "Sputnik",
		Delay = 2.8,
		Travel = 2.2,
		Pause = 0.2,
		Angle = 30,
		Distance = 34,
		Hop = 3,
		Hops = 5,
	},
}
-- Cenário do mapa (Workspace.Scenery) que só existe depois da queda. A nave cravada fica
-- escondida a abertura toda, porque quem aparece é a dela.
local AFTER_IMPACT = { "Crater", "Rim", "Scraps" }
local ALWAYS_HIDDEN = { "Wreck" }
local ALIEN_SCALE = 1.35
local ALIEN_START = 23

type Home = {
	Pivot: CFrame,
	Width: number,
	Depth: number,
	Chambers: { BaseLayout.Point },
	Base: Instance?,
}

type Hud = {
	Gui: ScreenGui,
	Caption: TextLabel,
	Skip: TextButton,
	Flash: Frame,
	Title: TextLabel,
}

-- Um quadro: chamado a cada frame com os segundos passados nele; devolve a câmera.
type Scene = (inside: number) -> CFrame

local Cutscene = {}

local function ease(p: number): number
	p = math.clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end

local function view(from: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(from, to)
end

local function sound(speed: number, volume: number)
	local new = Instance.new("Sound")
	new.SoundId = PING_ID
	new.PlaybackSpeed = speed
	new.Volume = volume
	Audio.Add(new)
	new.Parent = SoundService
	new:Play()
	Debris:AddItem(new, 6)
end

local function setScenery(names: { string }, hidden: boolean)
	local scenery = Workspace:FindFirstChild("Scenery")
	for _, name in names do
		local model = scenery and scenery:FindFirstChild(name)
		if not model then
			continue
		end
		for _, piece in model:GetDescendants() do
			if piece:IsA("BasePart") then
				piece.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
end

local function findHome(player: Player): Home
	local index = player:GetAttribute("PlotIndex")
	local slot = if type(index) == "number" then index else 1
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(`Plot{slot}`)
	local base = plot and plot:FindFirstChild("Base")
	local level = player:GetAttribute("BaseLevel")
	local config = BaseLevels.List[if type(level) == "number" then level else 1] or BaseLevels.List[1]
	local room = BaseLayout.Room(config.Chambers)
	local point = BaseLayout.PlotPosition(slot, Plots.Count, Plots.RingRadius)
	local pivot =
		CFrame.lookAt(Vector3.new(point.X, Plots.GroundY, point.Z), Vector3.new(0, Plots.GroundY, 0))
	return { Pivot = pivot, Width = room.Width, Depth = room.Depth, Chambers = room.Chambers, Base = base }
end

local function chamberLight(home: Home, slot: number): BasePart?
	local chambers = home.Base and home.Base:FindFirstChild("Chambers")
	local chamber = chambers and chambers:FindFirstChild(`Chamber{slot}`)
	local light = chamber and chamber:FindFirstChild("Light")
	return if light and light:IsA("BasePart") then light else nil
end

local function buildHud(): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "CutsceneHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 21
	gui:SetAttribute(Takeover.Attribute, true)

	local sink = Instance.new("TextButton")
	sink.AutoButtonColor = false
	sink.Text = ""
	sink.BackgroundTransparency = 1
	sink.Size = UDim2.fromScale(1, 1)
	sink.Parent = gui

	local function bar(name: string, y: number): Frame
		local new = Instance.new("Frame")
		new.Name = name
		new.AnchorPoint = Vector2.new(0, y)
		new.Position = UDim2.fromScale(0, y)
		new.Size = UDim2.fromScale(1, BAR)
		new.BackgroundColor3 = Color3.new(0, 0, 0)
		new.BorderSizePixel = 0
		new.ZIndex = 3
		new.Parent = gui
		return new
	end
	bar("Top", 0)
	local bottom = bar("Bottom", 1)

	local caption = Widgets.FitLabel(bottom, "", 24, Color3.new(1, 1, 1))
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale(0.5, 0.5)
	caption.Size = UDim2.new(1, -(SKIP_WIDTH + 24) * 2, 1, -8)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	caption.RichText = true
	caption.ZIndex = 4

	local button = Kit.Button(bottom, "Skip", Theme.Colors.SurfaceRaised, Theme.Radius.Small)
	local skip = button.Root
	-- Encosta no canto: no celular a tarja é mais baixa que o dedo e o botão sobe um pouco.
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -12, 1, -4)
	skip.Size = UDim2.fromOffset(SKIP_WIDTH, SKIP_HEIGHT)
	skip.Visible = false
	skip.ZIndex = 5
	local word = Kit.Label(button.Face, "Label", "PULAR", Theme.TextSize.Small, Theme.Colors.Text)
	word.Size = UDim2.new(1, -34, 1, 0)
	word.Position = UDim2.fromOffset(6, 0)
	local forward = Icons.new(button.Face, "Skip", UDim2.fromOffset(22, 22))
	forward.AnchorPoint = Vector2.new(1, 0.5)
	forward.Position = UDim2.new(1, -8, 0.5, 0)

	local title = Widgets.FitLabel(gui, Config.Title, 64, Colors.Yellow)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, BAR + 0.01)
	title.Size = UDim2.fromScale(0.8, 0.14)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Panel
	stroke.Thickness = 3
	stroke.Parent = title

	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 2
	flash.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { Gui = gui, Caption = caption, Skip = skip, Flash = flash, Title = title }
end

-- Monta os quadros. Tudo o que for criado vai para `folder`; o que for alterado no mundo
-- devolve o jeito de desfazer em `undo`.
local function buildScenes(
	folder: Folder,
	hud: Hud,
	home: Home,
	dim: ColorCorrectionEffect,
	undo: { () -> () }
): { [string]: Scene }
	local ground = Plots.GroundY
	local crater = Vector3.new(0, ground, 0)
	local random = Random.new(7)

	local ship: Model? = nil
	local fire: ParticleEmitter? = nil
	local smoke: ParticleEmitter? = nil
	local glow: Part? = nil
	local wave: Part? = nil
	local rest = Map.Wreck
	local crashed = CFrame.new(crater + Vector3.new(0, rest.Height, 0))
		* CFrame.Angles(math.rad(rest.PitchDegrees), 0, math.rad(rest.RollDegrees))

	local function impact()
		if glow then
			return
		end
		setScenery(AFTER_IMPACT, false)
		if ship then
			ship:PivotTo(crashed)
		else
			local new = Props.Ship(folder)
			new:PivotTo(crashed)
			ship = new
		end
		if fire then
			fire.Enabled = false
		end
		smoke = Props.Smoke(folder, crater + Vector3.new(6, 1, 6))
		if smoke then
			smoke.Rate = 14
			smoke:Emit(30)
		end
		glow = Props.Disc(
			folder,
			0.3,
			1,
			CFrame.new(crater + Vector3.new(0, 0.4, 0)),
			Colors.Green,
			Enum.Material.Neon
		)
		wave = Props.Disc(
			folder,
			2,
			1,
			CFrame.new(crater + Vector3.new(0, 2, 0)),
			Color3.new(1, 1, 1),
			Enum.Material.Neon
		)
		-- Sem o clarão de tela cheia para quem pede menos movimento.
		if not Accessibility.ReducedMotion() then
			hud.Flash.BackgroundTransparency = 0
			TweenService:Create(hud.Flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
		end
		sound(0.12, 2)
		sound(0.07, 2)
	end

	local function spread(since: number)
		if glow then
			local size = 4 + 52 * ease(since / 0.8)
			glow.Size = Vector3.new(0.3, size, size)
			glow.Transparency = 0.45 + 0.1 * math.sin(since * 6)
		end
		if wave then
			local size = 4 + 200 * math.clamp(since / 1.2, 0, 1)
			wave.Size = Vector3.new(2, size, size)
			wave.Transparency = math.clamp(0.3 + since / 1.2 * 0.7, 0, 1)
		end
	end

	local function desert(inside: number): CFrame
		local p = inside / 5
		return view(
			-- Entre dois terrenos, para não nascer dentro de um laboratório.
			Vector3.new(335, ground + 46, 140):Lerp(Vector3.new(245, ground + 38, 110), p),
			Vector3.new(-40, ground + 50, -20):Lerp(Vector3.new(-60, ground + 70, -40), ease(p))
		)
	end

	local function crash(inside: number): CFrame
		local from = Vector3.new(165, ground + 52, 180)
			:Lerp(Vector3.new(105, ground + 44, 120), ease(inside / 6))
		if inside < IMPACT_AT then
			if not ship then
				ship, fire = Props.Ship(folder)
				sound(0.3, 1)
			end
			local p = (inside / IMPACT_AT) ^ 1.6
			local at = SHIP_FROM:Lerp(crater + Vector3.new(0, 3, 0), p)
			local spin = CFrame.Angles(math.rad(18), inside * 5, math.rad(-15))
			if ship then
				ship:PivotTo(CFrame.new(at) * spin)
			end
			return view(from, at:Lerp(crater, 0.25))
		end
		impact()
		local since = inside - IMPACT_AT
		spread(since)
		local shake = if Accessibility.ReducedMotion() then 0 else 4 * math.exp(-since * 2.5)
		local offset =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
		return view(from + offset * shake, crater + Vector3.new(0, 12, 0) + offset * shake * 0.5)
	end

	type Actor = { Plan: Runaway, Model: Model, Yawn: BillboardGui, Mound: Part?, Heading: Vector3 }
	local actors: { Actor }? = nil

	local function escape(inside: number): CFrame
		impact()
		spread(3.4 + inside)
		local cast: { Actor } = actors or {}
		if not actors then
			for _, plan in RUNAWAYS do
				local alien, yawn = Props.Alien(folder, plan.Species)
				alien:ScaleTo(ALIEN_SCALE)
				local angle = math.rad(plan.Angle)
				table.insert(cast, {
					Plan = plan,
					Model = alien,
					Yawn = yawn,
					Mound = nil,
					Heading = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				})
			end
			actors = cast
		end
		for _, actor in cast do
			local plan = actor.Plan
			local t = inside - plan.Delay
			local walk = math.clamp(t / plan.Travel, 0, 1)
			local buried = math.clamp((t - plan.Travel - plan.Pause) / 0.7, 0, 1)
			local position = crater
				+ actor.Heading * (ALIEN_START + (plan.Distance - ALIEN_START) * walk)
				+ Vector3.new(
					0,
					2.7 + math.abs(math.sin(walk * plan.Hops * math.pi)) * plan.Hop - buried * 8,
					0
				)
			position += Vector3.new(0, Ground.Height(position.X, position.Z), 0)
			-- O Zorp para, vira para a câmera e boceja antes de sumir.
			local facing = if walk >= 1 and plan.Pause > 1 then Vector3.new(1, 0, 1).Unit else actor.Heading
			local pose = CFrame.lookAt(position, position + facing)
			actor.Model:PivotTo(if t < 0 then CFrame.new(0, -50, 0) else pose)
			actor.Yawn.Enabled = plan.Pause > 1 and walk >= 1 and buried <= 0
			if buried > 0 and not actor.Mound then
				local at = crater + actor.Heading * plan.Distance
				at += Vector3.new(0, Ground.Height(at.X, at.Z), 0)
				actor.Mound =
					Props.Ball(folder, 5, CFrame.new(at + Vector3.new(0, -1.2, 0)), ROCK, Enum.Material.Slate)
				sound(0.6, 0.5)
			end
		end
		local p = ease(inside / 7)
		return view(
			Vector3.new(56, ground + 18, 60):Lerp(Vector3.new(48, ground + 12, 52), p),
			crater + Vector3.new(19, 3, 19)
		)
	end

	local function localPoint(x: number, y: number, z: number): Vector3
		return home.Pivot:PointToWorldSpace(Vector3.new(x, y, z))
	end
	local front = -home.Depth / 2
	-- Abaixo do alto do vão da porta, por onde a câmera entra.
	local inLab = localPoint(0, 8.5, front + 3)
	local labFocus = localPoint(0, 3, home.Depth / 4)

	local door: Part? = nil
	local bip: Model? = nil
	local lit = 0
	local lights: { { Part: BasePart, Color: Color3, Material: Enum.Material } } = {}
	local lightsReady = false

	local function restoreLights()
		for _, light in lights do
			light.Part.Color = light.Color
			light.Part.Material = light.Material
		end
	end
	table.insert(undo, restoreLights)

	local function placeBip(at: Vector3, lookAt: Vector3, scale: number, clock: number)
		local model = bip or Props.Bip(folder)
		bip = model
		model:ScaleTo(math.max(0.05, scale))
		local position = at + Vector3.new(0, math.sin(clock * 3) * 0.3, 0)
		model:PivotTo(CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z)))
	end

	local function lab(inside: number): CFrame
		if not lightsReady then
			lightsReady = true
			for slot = 1, #home.Chambers do
				local part = chamberLight(home, slot)
				if part then
					table.insert(lights, { Part = part, Color = part.Color, Material = part.Material })
					part.Color = LIGHT_OFF
					part.Material = Enum.Material.SmoothPlastic
				end
			end
			door = Props.Part(
				folder,
				Vector3.new(10, 10, 0.8),
				home.Pivot * CFrame.new(0, 6, front - 0.6),
				Color3.fromRGB(124, 84, 52),
				Enum.Material.WoodPlanks
			)
		end
		-- A fachada discreta sobe e a câmera entra.
		if door then
			door.CFrame = home.Pivot * CFrame.new(0, 6 + 11 * ease((inside - 0.5) / 1), front - 0.6)
		end
		local count = math.clamp(math.floor((inside - 1.6) / 0.25) + 1, 0, #lights)
		while lit < count do
			lit += 1
			local light = lights[lit]
			light.Part.Color = light.Color
			light.Part.Material = light.Material
			sound(0.8 + lit * 0.06, 0.4)
		end
		dim.Brightness = -0.3 * (1 - ease((inside - 1.6) / 1.8))
		local p = ease(inside / 2.2)
		local from = localPoint(0, 6, front - 26):Lerp(inLab, p)
		if inside >= 2.9 then
			if not bip then
				sound(1.9, 0.7)
				task.delay(0.12, sound, 2.4, 0.7)
			end
			placeBip(localPoint(4, 7.5, front + 14), from, ease((inside - 2.9) / 0.4), inside)
		end
		return view(from, localPoint(0, 5, front):Lerp(labFocus, p))
	end

	local beams: { Part } = {}

	local function rivals(inside: number): CFrame
		dim.Brightness = 0
		restoreLights()
		if bip then
			bip:Destroy()
			bip = nil
		end
		local own = home.Pivot.Position
		local count = math.clamp(math.floor((inside - 1.1) / 0.32) + 1, 0, Plots.Count)
		while #beams < count do
			local point = BaseLayout.PlotPosition(#beams + 1, Plots.Count, Plots.RingRadius)
			local at = Vector3.new(point.X, ground + 60, point.Z)
			local mine = (at - Vector3.new(own.X, at.Y, own.Z)).Magnitude < 1
			local beam = Props.Disc(
				folder,
				120,
				7,
				CFrame.new(at),
				if mine then Colors.Green else Colors.Yellow,
				Enum.Material.Neon
			)
			beam.Transparency = 0.35
			table.insert(beams, beam)
			sound(1.1 + #beams * 0.08, 0.35)
		end
		local outward = Vector3.new(own.X, 0, own.Z).Unit
		local high = outward * 780 + Vector3.new(0, ground + 560, 0)
		local p = ease(inside / 3.5)
		-- Sobe primeiro e só depois se afasta, para não atravessar as paredes.
		local from = inLab:Lerp(high, p) + Vector3.new(0, 60 * math.sin(p * math.pi), 0)
		return view(from, labFocus:Lerp(Vector3.new(0, ground, 0), ease(inside / 2.5)))
	end

	local eyes: { Part } = {}
	local shadows: { Part } = {}

	local function chamber(inside: number): CFrame
		for _, beam in beams do
			beam.Transparency = 1
		end
		local first = home.Chambers[1]
		local focus = localPoint(first.X + 3, 4.5, first.Z)
		local p = ease(inside / 2.8)
		local from = localPoint(6, 40, front - 14):Lerp(localPoint(4, 9, front + 13), p)
		local light = chamberLight(home, 1)
		if light then
			local on = inside % 0.8 < 0.4
			light.Color = if on then Colors.Yellow else LIGHT_OFF
		end
		-- O BIP fica ao lado da câmara vazia, sem tapar.
		placeBip(localPoint(first.X + 11, 6.5, first.Z - 5), from, 1, inside)
		hud.Title.Visible = inside >= 3.2
		-- Os olhos do Null no canto escuro: aparecem, piscam uma vez e somem.
		if #eyes == 0 then
			local corner = home.Pivot * CFrame.new(-home.Width / 2 + 4, 11.5, home.Depth / 2 - 0.5)
			-- A sombra: manchas chapadas na parede do fundo, uma dentro da outra.
			for _, diameter in { 8, 5.5, 3.5 } do
				local shadow = Props.Ball(folder, 1, corner, Color3.new(0, 0, 0))
				shadow.Shape = Enum.PartType.Cylinder
				shadow.Size = Vector3.new(0.05 + (8 - diameter) * 0.02, diameter, diameter)
				shadow.CFrame = corner * CFrame.Angles(0, math.pi / 2, 0)
				shadow.Transparency = 1
				table.insert(shadows, shadow)
			end
			for _, side in { -1, 1 } do
				local eye = Props.Ball(
					folder,
					0.7,
					corner * CFrame.new(side * 0.75, 0, -0.5),
					Color3.new(1, 1, 1),
					Enum.Material.Neon
				)
				eye.Transparency = 1
				table.insert(eyes, eye)
			end
		end
		local lurking = inside >= 3.8 and inside < 5.4
		local open = lurking and not (inside >= 4.6 and inside < 4.78)
		for _, shadow in shadows do
			shadow.Transparency = if lurking then 0.55 else 1
		end
		for _, eye in eyes do
			eye.Transparency = if open then 0 else 1
		end
		return view(from, focus)
	end

	return {
		Desert = desert,
		Crash = crash,
		Escape = escape,
		Lab = lab,
		Rivals = rivals,
		Chamber = chamber,
	}
end

local function run(hud: Hud, scenes: { [string]: Scene })
	local skipped = false
	local started = os.clock()
	local function skip()
		if Intro.CanSkip(os.clock() - started, Config.SkipAfterSeconds) then
			skipped = true
		end
	end
	hud.Skip.Activated:Connect(skip)
	local press = Typing.Keys(hud.Gui)
	local typing = ""
	local letters: { string } = {}
	local shown = 0
	ContextActionService:BindActionAtPriority(
		SKIP_ACTION,
		function(_, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				skip()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 200,
		Enum.KeyCode.Space,
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonB
	)

	task.spawn(Curtain.Open, 0.6)
	while not skipped do
		local t = os.clock() - started
		local index, inside = Intro.At(Config.Shots, t)
		if not index then
			break
		end
		local shot = Config.Shots[index]
		local camera = Workspace.CurrentCamera
		local scene = scenes[shot.Id]
		if camera and scene then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = scene(inside)
		end
		local caption = shot.Caption
		local since = inside - (CAPTION_AT[shot.Id] or 0)
		if not caption or since < 0 then
			typing = ""
			hud.Caption.Text = ""
		else
			-- O nome de quem fala aparece inteiro; a fala é digitada.
			local prefix = if shot.Speaker then `{shot.Speaker}: ` else ""
			if typing ~= caption then
				typing = caption
				letters = Typing.Letters(caption)
				shown = 0
				hud.Caption.MaxVisibleGraphemes = #Typing.Letters(prefix)
				hud.Caption.Text = if shot.Speaker
					then `<font color="#00E5FF">{shot.Speaker}:</font> {caption}`
					else caption
			end
			local count = math.min(math.floor(since * Typing.LettersPerSecond) + 1, #letters)
			while shown < count do
				shown += 1
				hud.Caption.MaxVisibleGraphemes = #Typing.Letters(prefix) + shown
				press(letters[shown], if shot.Speaker then BIP_PITCH else 1)
			end
		end
		hud.Skip.Visible = Intro.CanSkip(t, Config.SkipAfterSeconds)
		RunService.RenderStepped:Wait()
	end
end

-- Os bonecos (o do jogador parado no laboratório e os dos outros) não entram em cena. A
-- câmera do Roblox repõe a transparência local, então isto se repete a cada quadro.
local function hideCharacters(): () -> ()
	local names: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
	local function apply(transparency: number)
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if not character then
				continue
			end
			for _, piece in character:GetDescendants() do
				if piece:IsA("BasePart") or piece:IsA("Decal") then
					(piece :: any).LocalTransparencyModifier = transparency
				elseif piece:IsA("Humanoid") and transparency > 0 and not names[piece] then
					names[piece] = piece.DisplayDistanceType
					piece.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
			end
		end
	end
	local hiding = RunService.RenderStepped:Connect(function()
		apply(1)
	end)
	apply(1)
	return function()
		hiding:Disconnect()
		apply(0)
		for humanoid, kind in names do
			humanoid.DisplayDistanceType = kind
		end
	end
end

-- Toca a abertura inteira (ou até o jogador pular). Espera terminar.
function Cutscene.Play()
	local undo: { () -> () } = {}

	local folder = Instance.new("Folder")
	folder.Name = "IntroScene"
	folder.Parent = Workspace

	local clockTime = Lighting.ClockTime
	Lighting.ClockTime = DUSK_CLOCK
	local dim = Instance.new("ColorCorrectionEffect")
	dim.Name = "IntroDim"
	dim.Parent = Lighting
	local hud: Hud? = nil
	IntroState.SetPlaying(true)
	table.insert(undo, hideCharacters())
	setScenery(ALWAYS_HIDDEN, true)
	setScenery(AFTER_IMPACT, true)
	table.insert(undo, function()
		setScenery(ALWAYS_HIDDEN, false)
		setScenery(AFTER_IMPACT, false)
	end)

	local ok, problem = pcall(function()
		local new = buildHud()
		hud = new
		run(new, buildScenes(folder, new, findHome(Players.LocalPlayer), dim, undo))
	end)
	if not ok then
		warn(`[Abertura] {problem}`)
	end

	Curtain.Close(0.5)
	ContextActionService:UnbindAction(SKIP_ACTION)
	for _, restore in undo do
		restore()
	end
	if hud then
		hud.Gui:Destroy()
	end
	dim:Destroy()
	folder:Destroy()
	Lighting.ClockTime = clockTime
	IntroState.SetPlaying(false)
end

return Cutscene
