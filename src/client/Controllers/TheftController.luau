--!strict
-- O roubo na tela: borda vermelha e sirene para a vítima, faixa com o que está acontecendo,
-- seta até o próprio laboratório, Bastão Atordoante (botão no toque, tecla R no teclado),
-- contorno nos ladrões que dá para bater, estrelas em quem está atordoado, o alien voltando
-- voando e os avisos curtos (Toast). Só interface: quem decide tudo é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)

local RED = Color3.fromRGB(255, 45, 45)
local ORANGE = Color3.fromRGB(255, 140, 0)
local GREEN = Color3.fromRGB(150, 255, 90)
local CYAN = Color3.fromRGB(0, 229, 255)
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"
local SIREN_SECONDS = 0.45
local TOAST_SECONDS = 3.5
local MAX_TOASTS = 3
local FLIGHT_SECONDS = 0.9
local HOME_RADIUS = 28

local player = Players.LocalPlayer

local TheftController = {}

local function rootOf(who: Player): BasePart?
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function corner(parent: Instance, radius: UDim)
	local new = Instance.new("UICorner")
	new.CornerRadius = radius
	new.Parent = parent
end

local function label(parent: Instance, size: number, color: Color3): TextLabel
	local new = Instance.new("TextLabel")
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextSize = size
	new.TextColor3 = color
	new.TextStrokeTransparency = 0.3
	new.TextWrapped = true
	new.Text = ""
	new.Parent = parent
	return new
end

local function screen(name: string, order: number, ignoreInset: boolean): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	gui.IgnoreGuiInset = ignoreInset
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- Posição do centro do próprio laboratório (o terreno é fixo).
local function homePosition(): Vector3?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = if type(index) == "number" and plots then plots:FindFirstChild(`Plot{index}`) else nil
	return if plot and plot:IsA("Model") then plot.WorldPivot.Position else nil
end

local function speciesName(who: Player): string
	local id = who:GetAttribute("CarrySpecies")
	local species = if type(id) == "string" then Species.ById[id] else nil
	return if species then species.DisplayName else "alien"
end

-- O jogador local pode bater neste ladrão (o alien é dele ou de um amigo)?
local function isHittable(thief: Player): boolean
	local defenders = thief:GetAttribute("CarryDefenders")
	return thief ~= player
		and thief:GetAttribute("CarryingFrom") ~= nil
		and type(defenders) == "string"
		and string.find(defenders, `,{player.UserId},`, 1, true) ~= nil
end

local function flyHome(from: Vector3, to: Vector3, color: Color3)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 2.2
	ball.Color = color
	ball.Material = Enum.Material.Neon
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Position = from
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.8, 0)
	top.Parent = ball
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -0.8, 0)
	bottom.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(color)
	trail.Lifetime = 0.35
	trail.Parent = ball
	ball.Parent = Workspace

	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - started) / FLIGHT_SECONDS)
		ball.CFrame = CFrame.new(from:Lerp(to + Vector3.new(0, 3, 0), alpha))
		if not Accessibility.ReducedMotion() then
			local arc = Vector3.new(0, math.sin(alpha * math.pi) * 18, 0)
			ball.CFrame = (ball.CFrame + arc) * CFrame.Angles(alpha * 14, 0, alpha * 9)
		end
		if alpha >= 1 then
			connection:Disconnect()
			ball:Destroy()
		end
	end)
end

function TheftController:Start()
	local touch = false
	local slots: any = nil

	-- Borda vermelha piscando (cobre a tela toda, sem tapar nada).
	local borderGui = screen("TheftBorder", 0, true)
	local border = Instance.new("Frame")
	border.Size = UDim2.new(1, -16, 1, -16)
	border.Position = UDim2.fromOffset(8, 8)
	border.BackgroundTransparency = 1
	border.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = RED
	stroke.Thickness = 8
	stroke.Parent = border
	corner(border, UDim.new(0, 14))
	border.Parent = borderGui

	local hud = screen("TheftHud", 1, false)

	-- Faixa no alto: o que está acontecendo, e a seta para casa.
	-- A faixa toda toma a cor do aviso: vermelho no alarme, laranja nos outros.
	local banner, tintBanner = Plate.Alarm(hud, "Banner", RED)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, 100)
	limit.Parent = banner
	local headline = label(banner, 17, Theme.Colors.Light)
	headline.Position = UDim2.fromOffset(8, 3)
	headline.Size = UDim2.new(1, -16, 0, 38)
	headline.TextScaled = true
	headline.TextStrokeTransparency = 0
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 18
	textLimit.Parent = headline
	local arrow = Icons.new(banner, "Arrow", UDim2.fromOffset(24, 24))
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.new(0.5, -60, 0, 52)
	local way = label(banner, 14, Color3.new(1, 1, 1))
	way.Position = UDim2.new(0.5, -44, 0, 42)
	way.Size = UDim2.fromOffset(150, 20)
	way.TextXAlignment = Enum.TextXAlignment.Left

	-- No toque, o Bastão toma o lugar do Arpão, no mesmo formato.
	local batonButton = Kit.Button(hud, "BatonButton", Theme.Colors.Danger, Theme.Radius.Round)
	local baton = batonButton.Root
	baton.AnchorPoint = Vector2.new(1, 1)
	baton.Visible = false
	local drawing = Icons.new(batonButton.Face, "Baton", UDim2.fromScale(0.52, 0.52))
	drawing.AnchorPoint = Vector2.new(0.5, 0)
	drawing.Position = UDim2.fromScale(0.5, 0.1)
	local batonName = Kit.Label(batonButton.Face, "Label", "BASTÃO", Theme.TextSize.Body, Theme.Colors.Light)
	batonName.Position = UDim2.fromScale(0, 0.62)
	batonName.Size = UDim2.fromScale(1, 0.26)
	Kit.Inked(batonName)

	local hint = label(hud, 18, ORANGE)
	hint.Name = "BatonHint"
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0.74, 40)
	hint.Size = UDim2.fromOffset(360, 26)
	hint.Text = "R: Bastão Atordoante"
	hint.Visible = false

	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.fromScale(0.5, 0.27)
	toasts.Size = UDim2.new(0.5, 0, 0, 160)
	toasts.BackgroundTransparency = 1
	local toastLimit = Instance.new("UISizeConstraint")
	toastLimit.MaxSize = Vector2.new(440, 160)
	toastLimit.Parent = toasts
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = toasts
	toasts.Parent = hud

	local toastCount = 0
	local function showToast(text: any, kind: any)
		if type(text) ~= "string" then
			return
		end
		local shown = {}
		for _, child in toasts:GetChildren() do
			if child:IsA("TextLabel") then
				-- O mesmo aviso repetido não empilha.
				if child.Text == text then
					child:Destroy()
				else
					table.insert(shown, child)
				end
			end
		end
		table.sort(shown, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for index = 1, #shown - MAX_TOASTS + 1 do
			shown[index]:Destroy()
		end
		toastCount += 1
		local color = if kind == "good" then GREEN elseif kind == "bad" then RED else CYAN
		local new = label(toasts, 16, color)
		new.LayoutOrder = toastCount
		new.Size = UDim2.fromScale(1, 0)
		new.AutomaticSize = Enum.AutomaticSize.Y
		new.BackgroundColor3 = Plate.Background
		new.TextColor3 = Theme.Colors.Light
		local edge = Kit.Outline(new, Theme.Stroke.Thick)
		edge.Color = color
		Accessibility.Backing(new, 0.2)
		new.Text = text
		corner(new, UDim.new(0, 12))
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 5)
		padding.PaddingBottom = UDim.new(0, 5)
		padding.PaddingLeft = UDim.new(0, 8)
		padding.PaddingRight = UDim.new(0, 8)
		padding.Parent = new
		task.delay(TOAST_SECONDS, function()
			if new.Parent then
				TweenService:Create(new, TweenInfo.new(0.3), {
					TextTransparency = 1,
					TextStrokeTransparency = 1,
					BackgroundTransparency = 1,
				}):Play()
				TweenService:Create(edge, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				task.wait(0.3)
				new:Destroy()
			end
		end)
	end

	local siren = Instance.new("Sound")
	siren.SoundId = BEEP_ID
	siren.Volume = 0.6
	Audio.Add(siren)
	siren.Parent = SoundService

	InputMode.Observe(function(value)
		touch = value
	end)
	TouchSlots.Observe(function(layout)
		slots = layout
		baton.Position = TouchSlots.Position(layout.Baton)
		baton.Size = TouchSlots.Size(layout.Baton)
	end)

	local swingReadyAt = 0
	local function swing()
		if
			os.clock() < swingReadyAt
			or PullState.IsActive()
			or TheftState.IsCarrying()
			or TheftState.IsStunned()
		then
			return
		end
		swingReadyAt = os.clock() + Security.Baton.CooldownSeconds
		NetClient.Send("BatonSwing")
		batonButton.Face.BackgroundColor3 = Theme.Colors.SurfaceRaised
		task.delay(Security.Baton.CooldownSeconds, function()
			batonButton.Face.BackgroundColor3 = Theme.Colors.Danger
		end)
	end
	baton.Activated:Connect(swing)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.R then
			swing()
		end
	end)

	NetClient.On("Toast", showToast)
	NetClient.On("AlienReturned", function(from: any, to: any, speciesId: any)
		local species = if type(speciesId) == "string" then Species.ById[speciesId] else nil
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" and species then
			flyHome(from, to, Color3.fromHex(Rarities.ById[species.Rarity].Color))
		end
	end)

	-- Marcas que ficam sobre os personagens, criadas e removidas conforme o estado.
	local outlines: { [Player]: Highlight } = {}
	local stars: { [Player]: BillboardGui } = {}

	local function setOutline(who: Player, wanted: boolean)
		local current: Highlight? = outlines[who]
		local character = who.Character
		if current and (not wanted or current.Parent ~= character) then
			current:Destroy()
			outlines[who] = nil
			current = nil
		end
		if wanted and not current and character then
			local new = Instance.new("Highlight")
			new.Name = "ThiefOutline"
			new.FillColor = RED
			new.FillTransparency = 0.7
			new.OutlineColor = RED
			new.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			new.Parent = character
			outlines[who] = new
		end
	end

	local function setStars(who: Player, wanted: boolean, clock: number)
		local current: BillboardGui? = stars[who]
		local head = who.Character and who.Character:FindFirstChild("Head")
		if current and (not wanted or current.Adornee ~= head) then
			current:Destroy()
			stars[who] = nil
			current = nil
		end
		if wanted and not current and head and head:IsA("BasePart") then
			local new = Instance.new("BillboardGui")
			new.Name = "StunStars"
			new.ResetOnSpawn = false
			new.Size = UDim2.fromOffset(90, 40)
			new.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
			new.AlwaysOnTop = true
			new.MaxDistance = 90
			new.Adornee = head
			for _ = 1, 3 do
				local star = Icons.new(new, "Star", UDim2.fromOffset(22, 22))
				star.AnchorPoint = Vector2.new(0.5, 0.5)
			end
			new.Parent = hud.Parent
			stars[who] = new
			current = new
		end
		if current then
			local index = 0
			local turn = if Accessibility.ReducedMotion() then 0 else clock * 6
			for _, star in current:GetChildren() do
				if star:IsA("Frame") then
					local angle = turn + index * math.pi * 2 / 3
					star.Position = UDim2.new(0.5, math.cos(angle) * 32, 0.5, math.sin(angle) * 10)
					index += 1
				end
			end
		end
	end

	Players.PlayerRemoving:Connect(function(who)
		local outline, star = outlines[who], stars[who]
		if outline then
			outline:Destroy()
		end
		if star then
			star:Destroy()
		end
		outlines[who] = nil
		stars[who] = nil
	end)

	local nextSiren = 0
	local sirenHigh = false

	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local clock = os.clock()
		local mine = rootOf(player)

		local robber: Player? = nil
		local friendRobber: Player? = nil
		local closeThief = false
		for _, other in Players:GetPlayers() do
			setStars(other, Steal.IsStunned(other:GetAttribute("StunnedUntil"), now), clock)
			local hittable = isHittable(other)
			setOutline(other, hittable)
			if other:GetAttribute("CarryingFrom") == player.UserId then
				robber = other
			elseif hittable then
				friendRobber = other
			end
			local theirs = rootOf(other)
			if hittable and mine and theirs then
				closeThief = closeThief
					or (theirs.Position - mine.Position).Magnitude <= Security.Baton.ButtonRange
			end
		end

		local carrying = TheftState.IsCarrying()
		local free = not carrying and not TheftState.IsStunned() and not PullState.IsActive()
		local showBaton = touch and free and closeThief
		TheftState.SetBatonMode(showBaton)
		baton.Visible = showBaton and slots ~= nil
		hint.Visible = not touch and free and closeThief

		-- Alarme da vítima.
		border.Visible = robber ~= nil
		if robber then
			-- Com menos movimento a borda fica acesa, sem piscar.
			local lit = Accessibility.ReducedMotion() or math.floor(clock * 4) % 2 == 0
			stroke.Transparency = if lit then 0 else 0.75
			if clock >= nextSiren then
				nextSiren = clock + SIREN_SECONDS
				sirenHigh = not sirenHigh
				siren.PlaybackSpeed = if sirenHigh then 1.25 else 0.85
				siren:Play()
			end
		end

		-- Faixa e seta.
		local goHome = false
		if carrying then
			local deadline = player:GetAttribute("CarryUntil")
			local left = if type(deadline) == "number" then math.max(0, math.ceil(deadline - now)) else 0
			headline.Text = `Leve {speciesName(player)} até uma câmara sua · {Format.Duration(left)}`
			tintBanner(ORANGE)
			goHome = true
		elseif robber then
			headline.Text = `ALARME! {robber.DisplayName} está levando seu {speciesName(robber)}!`
			tintBanner(RED)
			goHome = true
		elseif friendRobber then
			local victim = Players:GetPlayerByUserId(friendRobber:GetAttribute("CarryingFrom") :: number)
			headline.Text = `{if victim then victim.DisplayName else "Seu amigo"} está sendo roubado por `
				.. `{friendRobber.DisplayName}!`
			tintBanner(ORANGE)
		end
		local alert = carrying or robber ~= nil or friendRobber ~= nil
		TheftState.SetAlert(alert)
		banner.Visible = alert and not PullState.IsActive()

		local camera = Workspace.CurrentCamera
		local home = homePosition()
		local distance = if home and mine
			then Vector3.new(home.X - mine.Position.X, 0, home.Z - mine.Position.Z).Magnitude
			else 0
		local pointing = goHome and camera ~= nil and distance > HOME_RADIUS
		arrow.Visible = pointing
		way.Visible = pointing
		if pointing and camera and home then
			local relative = camera.CFrame:PointToObjectSpace(home)
			arrow.Rotation = math.deg(math.atan2(relative.X, -relative.Z))
			way.Text = `Sua base: {math.floor(distance)}`
		end

		-- No toque a faixa fica entre os menus e a Gosma.
		banner.Position = UDim2.new(0.5, 0, 0, 11)
		banner.Size =
			UDim2.new(1, if touch then -TouchLayout.TopReserve else 0, 0, if pointing then 66 else 44)
	end)
end

return TheftController
