--!strict
-- HUD da Gosma (GDD seção 13): placa no topo à direita com a gota saltando para fora, o total
-- grande e, embaixo, Gosma/s e o que está pronto para coletar. Quando a Gosma entra, gotas voam
-- do boneco até o contador, o valor ganho sobe ao lado e, se for muito, respinga do boneco. Tudo
-- lido dos atributos que o servidor replica no Player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ActionConfig = require(ReplicatedStorage.Shared.Config.ActionFx)
local ActionFx = require(ReplicatedStorage.Shared.Logic.ActionFx)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Burst = require(script.Parent.Parent.Effects.Burst)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local IntroState = require(script.Parent.Parent.State.Intro)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local Colors = Theme.Colors
local COUNT_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Voo das gotas: espalham perto do boneco e depois correm até o contador.
local DROPS = 6
local DROP_SIZE = 22
local SPREAD = 60
local SCATTER = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLY = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local STAGGER = 0.04
-- Ganhos em sequência (vender várias vezes) não empilham enxurradas.
local MIN_SECONDS_BETWEEN = 0.5
local BUMP = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)

local Gain = ActionConfig.Gain
-- O número do ganho: quanto sobe e quanto leva para entrar e sair.
local RISE = 18
local POP = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local LEAVE = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local GosmaHudController = {}

-- Gotinhas em escadinha.
local function chime(big: boolean)
	local pitches: { number } = if big then Gain.BigPitches else Gain.Pitches
	for index, pitch in pitches do
		task.delay((index - 1) * Gain.StepSeconds, function()
			local sound = Instance.new("Sound")
			sound.SoundId = Gain.Sound
			sound.Volume = Gain.Volume
			sound.PlaybackSpeed = pitch
			Audio.Add(sound, "Effects")
			sound.Parent = SoundService
			sound:Play()
			task.delay(2, function()
				sound:Destroy()
			end)
		end)
	end
end

local function screen(name: string, order: number, parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	gui.Parent = parent
	return gui
end

function GosmaHudController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local peek = Fusion.peek

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local gosma = scope:Value(0)
	local perSecond = scope:Value(0)
	local pending = scope:Value(0)
	-- O número "rola" até o valor novo em vez de pular.
	local shown = scope:Tween(gosma, COUNT_TWEEN)

	local function bind(name: string, state: any)
		local function sync()
			local value = player:GetAttribute(name)
			state:set(if type(value) == "number" then value else 0)
		end
		player:GetAttributeChangedSignal(name):Connect(sync)
		sync()
	end
	bind("Gosma", gosma)
	bind("GosmaPerSecond", perSecond)
	bind("GosmaPending", pending)

	local gui = screen("GosmaHud", 0, playerGui)
	local panel = Kit.Panel(gui, "GosmaPanel", Colors.Surface, Theme.Radius.Round)
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -19, 0, 11)
	panel.Size = UDim2.fromOffset(0, 48)
	panel.AutomaticSize = Enum.AutomaticSize.X
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 30)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = panel
	local bump = Instance.new("UIScale")
	bump.Parent = panel

	local numbers = Instance.new("Frame")
	numbers.Name = "Numbers"
	numbers.BackgroundTransparency = 1
	numbers.Size = UDim2.new(0, 76, 1, 0)
	numbers.AutomaticSize = Enum.AutomaticSize.X
	numbers.Parent = panel
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = numbers

	local function line(name: string, order: number, height: number, size: number, color: Color3)
		local label = Kit.Label(numbers, name, "", size, color)
		label.LayoutOrder = order
		label.Size = UDim2.fromOffset(0, height)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextXAlignment = Enum.TextXAlignment.Right
		return label
	end
	local total = line("Total", 1, 29, Theme.TextSize.Number, Colors.Text)
	local rate = line("Rate", 2, 14, Theme.TextSize.Tiny, Colors.TextMuted)
	scope:Hydrate(total)({
		Text = scope:Computed(function(use)
			return Format.Number(use(shown))
		end),
	})
	scope:Hydrate(rate)({
		Text = scope:Computed(function(use)
			local text = `+{Format.Number(use(perSecond))}/s`
			local ready = use(pending)
			return if ready >= 1 then `{text} · pronta {Format.Number(ready)}` else text
		end),
	})

	local drop = Icons.new(panel, "Drop", UDim2.fromOffset(42, 42))
	drop.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Meio para fora da placa, à esquerda (a posição conta a partir do recuo do texto).
	drop.Position = UDim2.new(0, -28, 0.5, -1)

	-- Gotas por cima do HUD, abaixo das janelas.
	local effects = screen("GosmaFx", 4, playerGui)
	local random = Random.new()

	-- De onde as gotas saem: o boneco, ou o meio da tela se a câmera não o vê.
	local function origin(): Vector2
		local camera = Workspace.CurrentCamera :: Camera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local point, visible = camera:WorldToScreenPoint(root.Position)
			if visible then
				return Vector2.new(point.X, point.Y) - effects.AbsolutePosition
			end
		end
		return camera.ViewportSize / 2
	end

	local current: TextLabel? = nil
	local shownAmount = 0
	local shownAt = 0

	-- "+1,2 mil" ao lado do contador; ganhos colados somam no mesmo número.
	local function announce(amount: number, big: boolean)
		local previous = current
		if previous and previous.Parent and os.clock() - shownAt < Gain.MergeSeconds then
			amount += shownAmount
			previous:Destroy()
		end
		shownAmount, shownAt = amount, os.clock()

		local size = if big then Theme.TextSize.Number else Theme.TextSize.Title
		local label = Kit.Label(
			effects,
			"Gain",
			`+{Format.Number(amount)}`,
			size,
			Color3.fromHex(ActionConfig.Colors.Gosma)
		)
		label.AnchorPoint = Vector2.new(1, 0.5)
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.Size = UDim2.fromOffset(0, 0)
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.TextStrokeTransparency = 0.2
		local anchor = panel.AbsolutePosition - effects.AbsolutePosition
		-- À esquerda da gota que sai da placa.
		local x, y = anchor.X - 30, anchor.Y + panel.AbsoluteSize.Y / 2
		current = label

		local still = Accessibility.ReducedMotion()
		label.Position = UDim2.fromOffset(x, if still then y else y + RISE)
		if not still then
			local scale = Instance.new("UIScale")
			scale.Scale = 0.5
			scale.Parent = label
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
			TweenService:Create(label, POP, { Position = UDim2.fromOffset(x, y) }):Play()
		end
		task.delay(Gain.HoldSeconds, function()
			if not label.Parent then
				return
			end
			local goal: { [string]: any } = { TextTransparency = 1, TextStrokeTransparency = 1 }
			if not still then
				goal.Position = UDim2.fromOffset(x, y - RISE)
			end
			local leave = TweenService:Create(label, LEAVE, goal)
			leave.Completed:Connect(function()
				label:Destroy()
			end)
			leave:Play()
		end)
	end

	-- Ganho grande: respingos verdes saltam do boneco.
	local function splash()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			Burst.Scatter(
				root.Position + Vector3.new(0, 1, 0),
				Color3.fromHex(ActionConfig.Colors.Gosma),
				Enum.Material.Neon,
				Gain.SplashCount,
				0.55,
				Gain.SplashSpeed,
				Gain.Gravity,
				Gain.SplashSeconds
			)
		end
	end

	local function fly(big: boolean)
		local from = origin()
		local to = drop.AbsolutePosition + drop.AbsoluteSize / 2 - effects.AbsolutePosition
		for index = 1, DROPS do
			local piece = Icons.new(effects, "Drop", UDim2.fromOffset(DROP_SIZE, DROP_SIZE))
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.Position = UDim2.fromOffset(from.X, from.Y)
			local near = from
				+ Vector2.new(random:NextNumber(-SPREAD, SPREAD), random:NextNumber(-SPREAD, SPREAD / 3))
			local scatter =
				TweenService:Create(piece, SCATTER, { Position = UDim2.fromOffset(near.X, near.Y) })
			local home = TweenService:Create(piece, FLY, { Position = UDim2.fromOffset(to.X, to.Y) })
			scatter.Completed:Connect(function()
				task.delay(index * STAGGER, function()
					home:Play()
				end)
			end)
			home.Completed:Connect(function()
				piece:Destroy()
				if index == DROPS then
					TweenService:Create(bump, BUMP, { Scale = 1.12 }):Play()
					chime(big)
				end
			end)
			scatter:Play()
		end
	end

	local last: number? = nil
	local lastFlight = 0
	player:GetAttributeChangedSignal("Gosma"):Connect(function()
		local value = player:GetAttribute("Gosma")
		if type(value) ~= "number" then
			return
		end
		local previous = last
		last = value
		-- O primeiro valor é o do perfil carregando, não um ganho.
		if not previous or value <= previous then
			return
		end
		if IntroState.IsActive() then
			return
		end
		local amount = value - previous
		local big = ActionFx.IsBigGain(Gain, amount, peek(perSecond))
		announce(amount, big)
		if os.clock() - lastFlight < MIN_SECONDS_BETWEEN then
			return
		end
		lastFlight = os.clock()
		if Accessibility.ReducedMotion() then
			chime(big)
			return
		end
		fly(big)
		if big then
			splash()
		end
	end)
	local first = player:GetAttribute("Gosma")
	last = if type(first) == "number" then first else nil
end

return GosmaHudController
