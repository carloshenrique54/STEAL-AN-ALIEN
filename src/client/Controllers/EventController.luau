--!strict
-- Eventos de servidor na tela: faixa no alto com sirene e contagem, o OVNI e as cápsulas caindo,
-- o céu esverdeado e os raios da tempestade. Só visual e som: a agenda vem dos atributos do
-- Workspace (EventId, EventPhase, EventEndsAt) e os efeitos que valem são do servidor.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Events = require(ReplicatedStorage.Shared.Config.Events)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local EventEffects = require(ReplicatedStorage.Shared.Logic.EventEffects)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)

local CYAN = Color3.fromRGB(95, 232, 255)
local GREEN = Color3.fromRGB(124, 255, 60)
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"
local SIREN_BEEPS = 10
local SIREN_SECONDS = 0.35
-- Mais perto que isto do centro, a seta para a Cratera some.
local ARRIVED_RADIUS = 100
local UFO_ENTRY_HEIGHT = 120
local UFO_LEAVE_SECONDS = 2.5
local BOLT_HEIGHT = 55
local BOLT_SECONDS = 0.3
local THEFT_BANNER_SPACE = 76

local player = Players.LocalPlayer
local random = Random.new()

local EventController = {}

local folder: Folder

local function neon(size: Vector3, color: Color3, parent: Instance, transparency: number?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function label(parent: Instance, y: number, height: number, size: number): TextLabel
	local new = Instance.new("TextLabel")
	new.BackgroundTransparency = 1
	new.Position = UDim2.fromOffset(8, y)
	new.Size = UDim2.new(1, -16, 0, height)
	new.Font = Enum.Font.FredokaOne
	new.TextScaled = true
	new.TextColor3 = Theme.Colors.Text
	new.BorderSizePixel = 0
	new.Text = ""
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = new
	new.Parent = parent
	return new
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function playBeep(sound: Sound, pitch: number, volume: number)
	sound.PlaybackSpeed = pitch
	sound.Volume = volume
	sound.TimePosition = 0
	sound:Play()
end

local function flash(position: Vector3, color: Color3, from: number, to: number, seconds: number)
	local ball = neon(Vector3.one * from, color, folder, 0.25)
	ball.Shape = Enum.PartType.Ball
	ball.Position = position
	TweenService:Create(ball, TweenInfo.new(seconds, Enum.EasingStyle.Quad), {
		Size = Vector3.one * to,
		Transparency = 1,
	}):Play()
	Debris:AddItem(ball, seconds + 0.1)
end

-- Raio em zigue-zague do céu até `target`.
local function lightning(target: Vector3, width: number)
	local top = target + Vector3.new(random:NextNumber(-8, 8), BOLT_HEIGHT, random:NextNumber(-8, 8))
	local previous = top
	local segments = 6
	for index = 1, segments do
		local point = top:Lerp(target, index / segments)
		if index < segments then
			point += Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3))
		end
		local length = (point - previous).Magnitude
		local piece = neon(Vector3.new(width, width, length), GREEN, folder)
		piece.CFrame = CFrame.lookAt(previous:Lerp(point, 0.5), point)
		TweenService:Create(piece, TweenInfo.new(BOLT_SECONDS), { Transparency = 1 }):Play()
		Debris:AddItem(piece, BOLT_SECONDS + 0.05)
		previous = point
	end
end

local function floatingText(position: Vector3, text: string, color: Color3)
	local holder = neon(Vector3.one * 0.2, color, folder, 1)
	holder.Position = position + Vector3.new(0, 5, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 40)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 140
	local content = label(gui, 0, 40, 30)
	content.Position = UDim2.fromScale(0, 0)
	content.Size = UDim2.fromScale(1, 1)
	content.TextColor3 = color
	content.Text = text
	gui.Parent = holder
	if not Accessibility.ReducedMotion() then
		TweenService:Create(holder, TweenInfo.new(2.2, Enum.EasingStyle.Quad), {
			Position = holder.Position + Vector3.new(0, 6, 0),
		}):Play()
	end
	Debris:AddItem(holder, 2.2)
end

type Ufo = { Model: Model, Beam: Part, BeamUntil: number }

local function buildUfo(): Ufo
	local model = Instance.new("Model")
	model.Name = "Ufo"
	-- Cilindros deitam no eixo X; girados, viram discos.
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	local hull = neon(Vector3.new(3, 20, 20), Color3.fromRGB(150, 160, 185), model)
	hull.Shape = Enum.PartType.Cylinder
	hull.Material = Enum.Material.SmoothPlastic
	hull.CFrame = flat
	local rim = neon(Vector3.new(0.8, 24, 24), CYAN, model, 0.15)
	rim.Shape = Enum.PartType.Cylinder
	rim.CFrame = flat
	local dome = neon(Vector3.one * 10, Color3.fromRGB(170, 255, 140), model, 0.25)
	dome.Shape = Enum.PartType.Ball
	dome.CFrame = CFrame.new(0, 2, 0)
	for index = 1, 8 do
		local angle = index / 8 * math.pi * 2
		local lamp = neon(Vector3.one * 1.6, Color3.fromRGB(255, 220, 70), model)
		lamp.Shape = Enum.PartType.Ball
		lamp.CFrame = CFrame.new(math.cos(angle) * 9, -1.6, math.sin(angle) * 9)
	end
	local beam = neon(Vector3.new(UFO_ENTRY_HEIGHT, 7, 7), CYAN, model, 1)
	beam.Name = "Beam"
	beam.Shape = Enum.PartType.Cylinder
	beam.CFrame = CFrame.new(0, -UFO_ENTRY_HEIGHT / 2, 0) * flat
	model.PrimaryPart = hull
	model.Parent = folder
	return { Model = model, Beam = beam, BeamUntil = 0 }
end

local function ufoCFrame(now: number, lift: number): CFrame
	local config = Events.Ufo
	local x, y, z =
		EventEffects.UfoOffset(config.FlightRadius, config.FlightHeight, config.FlightLapSeconds, now)
	-- O casco é o PrimaryPart e já nasce deitado: o giro entra por fora.
	return CFrame.new(x, Plots.GroundY + y + lift, z)
		* CFrame.Angles(0, now * 1.4, 0)
		* CFrame.Angles(0, 0, math.pi / 2)
end

local function dropCapsule(from: Vector3, to: Vector3, seconds: number)
	local ball = neon(Vector3.one * 3.2, CYAN, folder, 0.1)
	ball.Shape = Enum.PartType.Ball
	ball.Position = from
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1.2, 0)
	top.Parent = ball
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1.2, 0)
	bottom.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(CYAN)
	trail.Lifetime = 0.5
	trail.Parent = ball
	-- Marca no chão onde ela vai cair, visível de longe.
	local marker = neon(Vector3.new(BOLT_HEIGHT, 1, 1), CYAN, folder, 0.7)
	marker.Shape = Enum.PartType.Cylinder
	marker.CFrame = CFrame.new(to + Vector3.new(0, BOLT_HEIGHT / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)

	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - started) / math.max(0.1, seconds))
		-- Cai acelerando e vai direto na horizontal.
		ball.Position = Vector3.new(
			from.X + (to.X - from.X) * alpha,
			from.Y + (to.Y + 1.5 - from.Y) * alpha * alpha,
			from.Z + (to.Z - from.Z) * alpha
		)
		if alpha >= 1 then
			connection:Disconnect()
			ball:Destroy()
			marker:Destroy()
			flash(to + Vector3.new(0, 2, 0), CYAN, 3, 16, 0.5)
		end
	end)
end

function EventController:Start()
	folder = Instance.new("Folder")
	folder.Name = "EventFx"
	folder.Parent = Workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "EventHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 1
	gui.Parent = player:WaitForChild("PlayerGui")

	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	local edge = Plate.Paint(banner, Plate.Background, 14)
	banner.Parent = gui
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	-- O nome do evento numa tarja com a cor dele.
	local title = label(banner, 3, 22, 20)
	title.BackgroundTransparency = 0
	Kit.Corner(title, Theme.Radius.Small)
	Kit.Outline(title, Theme.Stroke.Thin)
	local timer = label(banner, 25, 18, 16)
	timer.TextColor3 = Theme.Colors.Light
	local hint = label(banner, 43, 16, 14)
	hint.TextColor3 = Plate.Soft
	-- Seta e distância até a Cratera, na Chuva de OVNIs.
	local arrow = Icons.new(banner, "Arrow", UDim2.fromOffset(24, 24), Theme.Colors.Accent)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.new(0.5, -56, 0, 71)
	local way = label(banner, 61, 20, 14)
	way.TextColor3 = Theme.Colors.Light
	way.Position = UDim2.new(0.5, -40, 0, 61)
	way.Size = UDim2.fromOffset(150, 20)
	way.TextXAlignment = Enum.TextXAlignment.Left

	local beep = Instance.new("Sound")
	beep.SoundId = BEEP_ID
	Audio.Add(beep)
	beep.Parent = SoundService
	local zap = Instance.new("Sound")
	zap.SoundId = BEEP_ID
	Audio.Add(zap)
	zap.Parent = SoundService

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "RadStormTint"
	tint.Parent = Lighting

	local touch = false
	InputMode.Observe(function(value)
		touch = value
	end)

	local ufo: Ufo? = nil
	local shownKey = ""
	local sirenLeft = 0
	local nextSiren = 0
	local sirenHigh = false
	local lastCount = 0
	local nextBolt = 0
	local stormy = false

	local function setStorm(value: boolean)
		if stormy == value then
			return
		end
		stormy = value
		TweenService:Create(tint, TweenInfo.new(1.5), {
			TintColor = if value then Color3.fromRGB(196, 255, 180) else Color3.new(1, 1, 1),
			Contrast = if value then 0.08 else 0,
		}):Play()
	end

	local function dismissUfo()
		local leaving = ufo
		if not leaving then
			return
		end
		ufo = nil
		leaving.Beam.Transparency = 1
		local started = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function()
			local alpha = math.min(1, (os.clock() - started) / UFO_LEAVE_SECONDS)
			leaving.Model:PivotTo(ufoCFrame(Workspace:GetServerTimeNow(), UFO_ENTRY_HEIGHT * alpha * alpha))
			if alpha >= 1 then
				connection:Disconnect()
				leaving.Model:Destroy()
			end
		end)
	end

	NetClient.On("CapsuleDrop", function(from: any, to: any, seconds: any)
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or type(seconds) ~= "number" then
			return
		end
		dropCapsule(from, to, seconds)
		if ufo then
			ufo.BeamUntil = os.clock() + 0.6
		end
	end)

	NetClient.On("StormStrike", function(position: any, mutationId: any)
		if typeof(position) ~= "Vector3" then
			return
		end
		local mutation = if type(mutationId) == "string" then Mutations.ById[mutationId] else nil
		lightning(position, if mutation then 1.2 else 0.7)
		if mutation then
			local color = Color3.fromHex(mutation.Color)
			flash(position, color, 4, 18, 0.7)
			floatingText(position, `+{mutation.DisplayName}!`, color)
		else
			flash(position, GREEN, 2, 7, 0.35)
		end
		local here = rootPosition()
		if here and (here - position).Magnitude < 90 then
			playBeep(zap, if mutation then 2.4 else 0.45, 0.35)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local clock = os.clock()
		local id = Workspace:GetAttribute("EventId")
		local phase = Workspace:GetAttribute("EventPhase")
		local endsAt = Workspace:GetAttribute("EventEndsAt")
		local event = if type(id) == "string" then Events.ById[id] else nil
		local running = event ~= nil and type(endsAt) == "number"
		local left = if running then math.max(0, math.ceil(endsAt :: number - now)) else 0

		-- Sirene a cada aviso e a cada começo.
		local key = if running then `{id}:{phase}` else ""
		if key ~= shownKey then
			shownKey = key
			sirenLeft = if running then SIREN_BEEPS else 0
			lastCount = 0
		end
		if sirenLeft > 0 and clock >= nextSiren then
			nextSiren = clock + SIREN_SECONDS
			sirenLeft -= 1
			sirenHigh = not sirenHigh
			playBeep(beep, if sirenHigh then 1.1 else 0.7, 0.45)
		elseif phase == "Warning" and sirenLeft == 0 and left >= 1 and left <= 3 and left ~= lastCount then
			lastCount = left
			playBeep(beep, 1.6, 0.5)
		end

		if event then
			local color = Color3.fromHex(event.Color)
			local warning = phase == "Warning"
			title.Text = Format.Upper(event.DisplayName)
			title.BackgroundColor3 = color
			edge.Color = color
			timer.Text = `{if warning then "Começa" else "Termina"} em {Format.Duration(left)}`
			hint.Text = if warning then event.WarningHint else event.Hint
		end

		-- Seta para o centro do mapa.
		local here = rootPosition()
		local distance = if here then Vector3.new(here.X, 0, here.Z).Magnitude else 0
		local pointing = running and id == "UfoRain" and distance > ARRIVED_RADIUS
		local camera = Workspace.CurrentCamera
		arrow.Visible = pointing
		way.Visible = pointing
		if pointing and camera then
			local relative = camera.CFrame:PointToObjectSpace(Vector3.new(0, Plots.GroundY, 0))
			arrow.Rotation = math.deg(math.atan2(relative.X, -relative.Z))
			way.Text = `Cratera: {math.floor(distance)}`
		end

		-- No toque, o puxão usa o alto da tela. A faixa de roubo tem prioridade sobre esta.
		banner.Visible = running and not (touch and PullState.IsActive())
		local top = if TheftState.IsAlert() then 11 + THEFT_BANNER_SPACE else 11
		local rowY = if touch then 40 else 61
		if touch and camera then
			-- Entre os menus e a Gosma. A seta toma o lugar da frase, para a faixa não crescer sobre
			-- os avisos.
			banner.Position = UDim2.new(0.5, 0, 0, top)
			banner.Size =
				UDim2.fromOffset(math.clamp(camera.ViewportSize.X - TouchLayout.TopReserve, 200, 300), 66)
			hint.Position = UDim2.fromOffset(8, 38)
			hint.Size = UDim2.new(1, -16, 0, 26)
			hint.Visible = not pointing
		else
			banner.Position = UDim2.new(0.5, 0, 0, top)
			banner.Size = UDim2.fromOffset(380, if pointing then 84 else 64)
			hint.Position = UDim2.fromOffset(8, 43)
			hint.Size = UDim2.new(1, -16, 0, 16)
			hint.Visible = true
		end
		arrow.Position = UDim2.new(0.5, -56, 0, rowY + 10)
		way.Position = UDim2.new(0.5, -40, 0, rowY)

		-- OVNI: desce durante o aviso, voa durante o evento e vai embora no fim.
		if running and id == "UfoRain" then
			local current = ufo or buildUfo()
			ufo = current
			local lift = if phase == "Warning"
				then UFO_ENTRY_HEIGHT * math.min(1, left / Events.WarningSeconds)
				else 0
			current.Model:PivotTo(ufoCFrame(now, lift))
			current.Beam.Transparency = if clock < current.BeamUntil then 0.7 else 1
		else
			dismissUfo()
		end

		-- Tempestade: céu esverdeado e raios de enfeite em volta do jogador.
		local storming = running and id == "RadStorm" and phase == "Active"
		setStorm(storming)
		if storming and here and clock >= nextBolt then
			nextBolt = clock + Events.Storm.AmbientBoltSeconds * random:NextNumber(0.6, 1.4)
			local angle = random:NextNumber(0, math.pi * 2)
			local reach = random:NextNumber(25, Events.Storm.AmbientBoltRadius)
			local x, z = here.X + math.cos(angle) * reach, here.Z + math.sin(angle) * reach
			lightning(Vector3.new(x, Plots.GroundY + Ground.Height(x, z), z), 0.35)
		end
	end)
end

return EventController
