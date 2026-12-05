--!strict
-- A primeira experiência na tela (GDD seção 2): seta no chão até o próximo destino, balão curto
-- com o que fazer, a câmara vazia piscando, o bocejo do primeiro alien e os confetes. Também
-- esconde os montinhos dos outros jogadores. Só interface: o passo vem do servidor (atributo
-- TutorialStep) e quem avança é ele.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Config = require(ReplicatedStorage.Shared.Config.Tutorial)
local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local Guide = require(ReplicatedStorage.Shared.Logic.Guide)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local TutorialLogic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local WatchBip = require(script.Parent.Parent.Effects.WatchBip)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local InputMode = require(script.Parent.Parent.State.InputMode)
local IntroState = require(script.Parent.Parent.State.Intro)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local BipFace = require(script.Parent.Parent.UI.BipFace)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local ARROW_COLOR = Color3.fromRGB(255, 222, 40)
local ARROWS = 10
local ARROW_SPACING = 4
local ARROW_FIRST = 4
local ARROW_FLOW = 7
-- Perto assim do destino a seta no chão some.
local ARRIVED = 7
local FLOOR_INSIDE = 1.15
local FLOOR_OUTSIDE = 0.2
local BLINK_SECONDS = 0.45
local DONE_SECONDS = 6
-- Quanto o convite para o relógio fica na tela sem ser tocado.
local WATCH_SECONDS = 25
-- Altura do botão do balão: o mínimo para o dedo.
local ACTION_HEIGHT = 44
local POP_ID = "rbxasset://sounds/electronicpingshort.wav"

local player = Players.LocalPlayer
local random = Random.new()

local TutorialController = {}

type Arrow = { Left: Part, Right: Part }

local function neon(parent: Instance, size: Vector3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = ARROW_COLOR
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function showArrow(arrow: Arrow, at: CFrame?)
	local transparency = if at then 0.1 else 1
	arrow.Left.Transparency = transparency
	arrow.Right.Transparency = transparency
	if at then
		arrow.Left.CFrame = at * CFrame.new(-0.6, 0, 0.1) * CFrame.Angles(0, math.rad(-45), 0)
		arrow.Right.CFrame = at * CFrame.new(0.6, 0, 0.1) * CFrame.Angles(0, math.rad(45), 0)
	end
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Terreno e base do próprio jogador.
local function home(): (Model?, Model?)
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = if type(index) == "number" and plots then plots:FindFirstChild(`Plot{index}`) else nil
	if not plot or not plot:IsA("Model") then
		return nil, nil
	end
	local base = plot:FindFirstChild("Base")
	return plot, if base and base:IsA("Model") then base else nil
end

local function partIn(base: Model?, ...: string): BasePart?
	local current: Instance? = base
	for _, name in { ... } do
		current = current and current:FindFirstChild(name)
	end
	return if current and current:IsA("BasePart") then current else nil
end

-- Pontos no mundo de onde o jogador está até o destino, saindo pela porta se preciso.
local function worldPath(plot: Model, base: Model, from: Vector3, to: Vector3): { Vector3 }
	local level = base:GetAttribute("Level")
	local config = if type(level) == "number" then BaseLevels.List[level] else nil
	if not config then
		return { from, to }
	end
	local room = BaseLayout.Room(config.Chambers)
	local pivot = plot.WorldPivot
	local a, b = pivot:PointToObjectSpace(from), pivot:PointToObjectSpace(to)
	local path = Guide.Path(room, { X = a.X, Z = a.Z }, { X = b.X, Z = b.Z })
	local points = { from }
	for _, point in path do
		table.insert(points, pivot:PointToWorldSpace(Vector3.new(point.X, 0, point.Z)))
	end
	return points
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Setinhas no chão ao longo do caminho, correndo na direção do destino.
local function layArrows(arrows: { Arrow }, plot: Model?, base: Model?, points: { Vector3 }, clock: number)
	local total = 0
	for index = 2, #points do
		total += flat(points[index] - points[index - 1]).Magnitude
	end
	local offset = ARROW_FIRST + (clock * ARROW_FLOW) % ARROW_SPACING
	for count, arrow in arrows do
		local wanted = offset + (count - 1) * ARROW_SPACING
		local at: CFrame? = nil
		if wanted < total - 3 then
			local walked = 0
			for index = 2, #points do
				local leg = flat(points[index] - points[index - 1])
				local length = leg.Magnitude
				if length > 0 and wanted <= walked + length then
					local position = flat(points[index - 1]) + leg.Unit * (wanted - walked)
					local inside = false
					if plot and base then
						local level = base:GetAttribute("Level")
						local config = if type(level) == "number" then BaseLevels.List[level] else nil
						if config then
							local here = plot.WorldPivot:PointToObjectSpace(position)
							inside = BaseLayout.Contains(BaseLayout.Room(config.Chambers), here.X, here.Z, 1)
						end
					end
					local lift = if inside
						then FLOOR_INSIDE
						else FLOOR_OUTSIDE + Ground.Height(position.X, position.Z)
					position += Vector3.new(0, lift, 0)
					at = CFrame.lookAt(position, position + leg.Unit)
					break
				end
				walked += length
			end
		end
		showArrow(arrow, at)
	end
end

local function confetti(parent: ScreenGui, color: Color3, from: UDim2, spread: number)
	if Accessibility.ReducedMotion() then
		return
	end
	for _ = 1, 40 do
		local piece = Instance.new("Frame")
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = from
		local size = random:NextInteger(6, 12)
		piece.Size = UDim2.fromOffset(size, size)
		piece.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), random:NextNumber(0, 0.5))
		piece.BorderSizePixel = 0
		piece.Rotation = random:NextInteger(0, 90)
		piece.Parent = parent
		local seconds = random:NextNumber(0.7, 1.3)
		local tween = TweenService:Create(piece, TweenInfo.new(seconds, Enum.EasingStyle.Quad), {
			Position = from + UDim2.fromOffset(
				random:NextInteger(-spread, spread),
				random:NextInteger(-spread // 2, spread)
			),
			Rotation = piece.Rotation + random:NextInteger(-360, 360),
			BackgroundTransparency = 1,
		})
		tween:Play()
		task.delay(seconds, function()
			piece:Destroy()
		end)
	end
end

local function yawn(alien: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Yawn"
	gui.Size = UDim2.fromOffset(180, 34)
	gui.StudsOffset = Vector3.new(0, 5.5, 0)
	gui.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(200, 230, 255)
	text.TextStrokeTransparency = 0
	text.Text = "*bocejo* z z z"
	text.Parent = gui
	gui.Parent = alien
	task.delay(3, function()
		gui:Destroy()
	end)
end

function TutorialController:Start()
	local playerGui = player:WaitForChild("PlayerGui")
	local spotsFolder = Workspace:WaitForChild("HidingSpots")

	-- Montinho dos outros: some da tela (e com ele o sinal no Detector e o alien na mira).
	local function hideForeign(spot: Instance)
		local owner = spot:GetAttribute("Owner")
		if owner ~= nil and owner ~= player.UserId then
			task.defer(function()
				spot.Parent = nil
			end)
		end
	end
	spotsFolder.ChildAdded:Connect(hideForeign)
	for _, spot in spotsFolder:GetChildren() do
		hideForeign(spot)
	end

	local function ownMound(): Instance?
		for _, spot in spotsFolder:GetChildren() do
			if spot:GetAttribute("Owner") == player.UserId then
				return spot
			end
		end
		return nil
	end

	local fx = Instance.new("Folder")
	fx.Name = "TutorialFx"
	fx.Parent = Workspace
	local arrows: { Arrow } = {}
	for _ = 1, ARROWS do
		table.insert(arrows, {
			Left = neon(fx, Vector3.new(0.45, 0.15, 1.8)),
			Right = neon(fx, Vector3.new(0.45, 0.15, 1.8)),
		})
	end

	local anchor = neon(fx, Vector3.one * 0.2)
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(44, 44)
	marker.AlwaysOnTop = true
	marker.Enabled = false
	local pointer = Icons.new(marker, "Arrow", UDim2.fromScale(1, 1), ARROW_COLOR)
	pointer.Rotation = 180
	marker.Parent = anchor

	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 3
	gui.Parent = playerGui

	local balloon = Instance.new("Frame")
	balloon.Name = "Balloon"
	balloon.AnchorPoint = Vector2.new(0.5, 0)
	balloon.BackgroundColor3 = Color3.new(1, 1, 1)
	balloon.Visible = false
	balloon.BackgroundColor3 = Theme.Colors.Surface
	Kit.Corner(balloon, Theme.Radius.Large)
	Kit.Outline(balloon)
	balloon.Parent = gui
	local words = Widgets.FitLabel(balloon, "", 19, Colors.Panel)
	words.TextWrapped = true
	words.TextTruncate = Enum.TextTruncate.None
	words.TextXAlignment = Enum.TextXAlignment.Center
	local face = BipFace.new(balloon)
	face.AnchorPoint = Vector2.new(0, 0.5)
	face.Position = UDim2.new(0, 8, 0.5, 0)

	local effects = Instance.new("ScreenGui")
	effects.Name = "TutorialEffects"
	effects.ResetOnSpawn = false
	effects.DisplayOrder = 7
	effects.Parent = playerGui

	local pop = Instance.new("Sound")
	pop.SoundId = POP_ID
	pop.Volume = 0.6
	Audio.Add(pop)
	pop.Parent = SoundService

	local function celebrate(color: Color3, from: UDim2)
		pop.PlaybackSpeed = 1.8
		pop:Play()
		confetti(effects, color, from, 220)
	end

	-- Mutação grátis: o balão pode ser dispensado (volta na próxima vez que entrar).
	local mutationDismissed = false
	local doneUntil = 0
	-- Depois do fim, o BIP apresenta o relógio até ele ser aberto (ou até aqui).
	local watchUntil = 0
	Watch.Observe(function(open)
		if open then
			watchUntil = 0
		end
	end)
	local bip = WatchBip.new()

	local button: TextButton? = nil
	local buttonMode = ""
	local function setButton(mode: string)
		if mode == buttonMode then
			return
		end
		buttonMode = mode
		if button then
			button:Destroy()
			button = nil
		end
		if mode == "" then
			return
		end
		local new = Widgets.Button(
			balloon,
			"Action",
			if mode == "Skip" then "PULAR" elseif mode == "Watch" then "ABRIR" else "OK",
			Theme.Colors.SurfaceRaised
		)
		-- Pendurado na beira de baixo: tem tamanho para o dedo sem roubar espaço do texto.
		new.AnchorPoint = Vector2.new(1, 0)
		new.Position = UDim2.new(1, -10, 1, -12)
		new.Size = UDim2.fromOffset(96, ACTION_HEIGHT)
		new.TextSize = Theme.TextSize.Small
		Kit.Outline(new)
		if mode == "Skip" then
			Widgets.Confirmed(new, function()
				NetClient.Send("TutorialSkip")
			end)
		elseif mode == "Watch" then
			new.Activated:Connect(function()
				Watch.Open("Catalog")
			end)
		else
			new.Activated:Connect(function()
				mutationDismissed = true
			end)
		end
		button = new
	end

	local previousStep: string? = nil
	local function onStep()
		local step = player:GetAttribute("TutorialStep")
		if type(step) ~= "string" then
			return
		end
		if previousStep == "Hunt" and step == "Unload" then
			celebrate(Color3.fromRGB(90, 255, 90), UDim2.fromScale(0.5, 0.45))
		elseif previousStep == "Collect" and step == "Runner" then
			celebrate(Colors.Cyan, UDim2.new(1, -80, 0, 36))
		elseif previousStep == "Runner" and step == "Done" then
			doneUntil = os.clock() + DONE_SECONDS
			watchUntil = doneUntil + WATCH_SECONDS
			celebrate(ARROW_COLOR, UDim2.fromScale(0.5, 0.4))
		end
		previousStep = step
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(onStep)
	onStep()

	local blinking: BasePart? = nil
	local blinkColor = Color3.new(1, 1, 1)
	local function blink(light: BasePart?, clock: number)
		if blinking and blinking ~= light then
			blinking.Color = blinkColor
		end
		if light then
			if blinking ~= light then
				blinkColor = light.Color
			end
			light.Color = if clock % (BLINK_SECONDS * 2) < BLINK_SECONDS then ARROW_COLOR else blinkColor
		end
		blinking = light
	end

	local yawned: Instance? = nil
	local touch = false
	InputMode.Observe(function(value)
		touch = value
	end)

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		-- No menu e na abertura o tutorial espera: nada de setas nem balão.
		if IntroState.IsActive() then
			balloon.Visible = false
			marker.Enabled = false
			layArrows(arrows, nil, nil, {}, clock)
			blink(nil, clock)
			bip(false)
			return
		end
		local step = player:GetAttribute("TutorialStep")
		local root = rootPart()
		local plot, base = home()
		local pulling = PullState.IsActive()
		local content: Config.Text? = nil
		local target: Vector3? = nil
		local light: BasePart? = nil
		local mode = ""

		if step == "Hunt" or step == "Runner" then
			mode = "Skip"
			local mound = ownMound()
			local rock = mound and mound:FindFirstChild("Rock")
			local alien = mound and mound:FindFirstChild("Alien")
			local out = mound ~= nil and mound:GetAttribute("State") == "Out"
			local claimed = alien ~= nil and alien:GetAttribute("ClaimedAt") ~= nil
			local at = if alien and alien:IsA("BasePart")
				then alien.Position
				elseif rock and rock:IsA("BasePart") then rock.Position
				else nil
			if step == "Hunt" and out and alien and alien:IsA("BasePart") and yawned ~= alien then
				yawned = alien
				yawn(alien)
			end
			if at and root then
				local phase = TutorialLogic.HuntPhase(
					pulling and claimed,
					out,
					mound ~= nil and mound:GetAttribute("Baited") == true,
					flat(at - root.Position).Magnitude,
					Config.BaitHintDistance
				)
				if phase == "Walk" then
					content = if step == "Hunt" then Config.Texts.Walk else Config.Texts.RunnerWalk
					target = at
				elseif phase == "Bait" then
					content = Config.Texts.Bait
					target = at
				elseif phase == "Wait" then
					content = Config.Texts.Wait
				elseif phase == "Fire" then
					content = Config.Texts.Fire
					target = at
				else
					content = if step == "Hunt" then Config.Texts.PullFirst else Config.Texts.PullRunner
				end
				-- Puxando outro alien qualquer, as instruções do montinho não valem.
				if pulling and not claimed then
					content = nil
					target = nil
				end
			end
			if step == "Hunt" then
				light = partIn(base, "Chambers", "Chamber1", "Light")
			end
		elseif step == "Unload" then
			mode = "Skip"
			content = Config.Texts.Unload
			local panel = partIn(base, "UnloadPanel")
			target = if panel then panel.Position else nil
			light = partIn(base, "Chambers", "Chamber1", "Light")
		elseif step == "Collect" then
			mode = "Skip"
			content = Config.Texts.Collect
			local panel = partIn(base, "CollectPanel")
			target = if panel then panel.Position else nil
		elseif clock < doneUntil then
			content = Config.Texts.Done
		elseif clock < watchUntil then
			mode = "Watch"
			content = Config.Texts.Watch
		elseif
			player:GetAttribute("MutationState") == "Free"
			and not mutationDismissed
			and (player:GetAttribute("GosmaPerSecond") or 0) > 0
		then
			local console = partIn(base, "MutationMachine", "Console")
			-- Junto à máquina o aviso já cumpriu o papel (e ficaria atrás da janela dela).
			if not (console and root and flat(console.Position - root.Position).Magnitude <= ARRIVED) then
				mode = "Dismiss"
				content = Config.Texts.FreeMutation
				target = if console then console.Position else nil
			end
		end

		blink(light, clock)

		local camera = Workspace.CurrentCamera
		local theft = TheftState.IsAlert()
		balloon.Visible = content ~= nil and not theft
		-- No puxão e com o menu aberto ele fica guardado, para não tapar a vista.
		bip(balloon.Visible and not pulling and not Watch.IsOpen())
		if content and camera then
			local gear = player:GetAttribute("GearTool")
			local tool = (type(gear) == "string" and Loadout.ToolById[gear])
				or Loadout.ToolById[Loadout.Default.Tool]
			words.Text = (
				string.gsub(if touch then content.Touch else content.Keyboard, "{button}", tool.Button)
			)
			local showButton = mode ~= "" and not pulling
			setButton(if showButton then mode else "")
			local event = Workspace:GetAttribute("EventPhase") ~= nil
			if touch then
				-- Durante o puxão a barra usa o alto da tela: o balão desce para o vão entre o
				-- analógico e o botão de puxar, deixando o alien à vista no meio.
				balloon.AnchorPoint = Vector2.new(0.5, if pulling then 1 else 0)
				balloon.Position = if pulling
					then UDim2.new(0.5, 0, 1, -8)
					else UDim2.new(0.5, 0, 0, if event then 86 else 11)
				balloon.Size =
					UDim2.fromOffset(math.clamp(camera.ViewportSize.X - TouchLayout.TopReserve, 220, 320), 74)
			else
				balloon.AnchorPoint = Vector2.new(0.5, 0)
				balloon.Position = UDim2.new(0.5, 0, 0, if event then 103 else 12)
				-- Janela estreita: encolhe para não cobrir a Gosma.
				balloon.Size = UDim2.fromOffset(math.clamp(camera.ViewportSize.X - 420, 280, 440), 76)
			end
			local width = if touch then 32 else 44
			face.Size = UDim2.fromOffset(width, width + BipFace.Extra)
			words.Position = UDim2.fromOffset(width + 14, 4)
			words.Size = UDim2.new(1, -(width + 22), 1, if showButton then -16 else -8)
		end

		if target and root and not pulling and not theft then
			local distance = flat(target - root.Position).Magnitude
			-- Com menos movimento, a seta não balança e as do chão ficam paradas.
			local moving = if Accessibility.ReducedMotion() then 0 else clock
			anchor.Position = target + Vector3.new(0, 6 + math.sin(moving * 5) * 0.7, 0)
			marker.Enabled = true
			local points = if plot and base
				then worldPath(plot, base, root.Position, target)
				else { root.Position, target }
			layArrows(arrows, plot, base, if distance > ARRIVED then points else {}, moving)
		else
			marker.Enabled = false
			layArrows(arrows, nil, nil, {}, clock)
		end
	end)
end

return TutorialController
