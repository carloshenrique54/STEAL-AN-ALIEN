--!strict
-- O desenho de cada minigame de captura: o indicador do quadro e o que o alien faz no mundo.
-- As regras ficam em shared/Logic/Minigames (o servidor decide); os comandos, no
-- MinigameController. Nada aqui avisa a hora de agir: quem mostra é o próprio alien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Minigames = require(ReplicatedStorage.Shared.Logic.Minigames)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local AlienPose = require(script.Parent.Parent.State.AlienPose)
local Icons = require(script.Parent.Parent.UI.Icons)
local Portrait = require(script.Parent.Parent.UI.Portrait)

export type Mode = "hold" | "tap" | "sides" | "choice"

export type Context = {
	Setup: { [string]: any },
	State: { [string]: any },
	-- Área livre do quadro (48 px de altura).
	Indicator: Frame,
	Alien: BasePart,
	-- Espécie do alien, para a figura dele dentro do desafio.
	Species: string,
	-- Os três botões de ponto (só no modo "choice").
	Choices: { TextButton },
	Held: (code: number) -> boolean,
	SetJerking: (jerking: boolean) -> (),
	-- Pisca a barra (verde para acerto, vermelho para erro) e solta uma palavra, se houver.
	Flash: (good: boolean, word: string?) -> (),
}

export type View = {
	OnState: (state: { [string]: any }) -> (),
	Step: (now: number, dt: number) -> (),
}

export type Kind = {
	Title: string,
	Mode: Mode,
	KeyHint: string,
	Create: (context: Context) -> View,
}

local TRACK = Color3.fromRGB(18, 20, 40)
local CYAN = Color3.fromRGB(0, 229, 255)
local GREEN = Color3.fromRGB(90, 230, 120)
local YELLOW = Color3.fromRGB(255, 205, 40)
local RED = Color3.fromRGB(255, 70, 70)
local WHITE = Color3.new(1, 1, 1)
-- Distância (studs) para os lados no Cabo de guerra e no Cadê ele?.
local SIDE_STEP = 6

local function box(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function dot(parent: Instance, color: Color3, diameter: number): Frame
	local frame = box(parent, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(diameter, diameter), color)
	frame.AnchorPoint = Vector2.new(0.5, 0.5);
	(frame:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	return frame
end

local function text(parent: Instance, content: string, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 14
	label.TextColor3 = WHITE
	label.TextStrokeTransparency = 0.3
	label.Text = content
	label.Parent = parent
	return label
end

local function arrowIcon(parent: Frame, name: string)
	local drawing = Icons.new(parent, name, UDim2.fromOffset(22, 22))
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
end

-- O próprio alien, em figura 3D, numa ficha redonda da cor dele.
local function critter(parent: Instance, context: Context, diameter: number): Frame
	local token = dot(parent, context.Alien.Color:Lerp(TRACK, 0.5), diameter)
	Portrait.new(token, context.Species, false)
	return token
end

local function cameraRight(): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector3.xAxis
	end
	local flat = camera.CFrame.RightVector * Vector3.new(1, 0, 1)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis
end

-- Contador em bolinhas: as primeiras count acesas.
local function pips(parent: Instance, total: number, position: UDim2, color: Color3): (count: number) -> ()
	local dots: { Frame } = {}
	for index = 1, total do
		local pip = dot(parent, TRACK, 10)
		pip.Position = position + UDim2.fromOffset((index - 1) * 14, 0)
		dots[index] = pip
	end
	return function(count)
		for index, pip in dots do
			pip.BackgroundColor3 = if index <= count then color else TRACK
		end
	end
end

local function dorminhoco(context: Context): View
	local noise: number = context.State.Noise
	local title = text(context.Indicator, "Barulho", UDim2.new(), UDim2.new(0.5, 0, 0, 16))
	title.TextXAlignment = Enum.TextXAlignment.Left
	local mood = text(context.Indicator, "", UDim2.fromScale(0.5, 0), UDim2.new(0.5, 0, 0, 16))
	mood.TextXAlignment = Enum.TextXAlignment.Right
	local track = box(context.Indicator, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 22), TRACK)
	local fill = box(track, UDim2.new(), UDim2.fromScale(0, 1), GREEN)
	local limit = box(track, UDim2.new(1, -4, 0, -3), UDim2.new(0, 4, 1, 6), RED)
	limit.ZIndex = 2
	AlienPose.Set(context.Alien, function(base)
		local clock = os.clock()
		return base + Vector3.new(math.sin(clock * 40) * noise * 0.7, math.sin(clock * 2) * 0.2, 0), 0
	end)
	return {
		OnState = function(state)
			noise += (state.Noise - noise) * 0.2
		end,
		Step = function(now, dt)
			if now >= context.Setup.StartedAt then
				local change = if context.Held(1)
					then dt / context.Setup.NoiseRiseSeconds
					else -dt / context.Setup.NoiseFallSeconds
				noise = math.clamp(noise + change, 0, 1)
			end
			-- O alien reage ao barulho (bolha e olhos, no AlienAnimationController).
			context.Alien:SetAttribute("Noise", noise)
			fill.Size = UDim2.fromScale(noise, 1)
			fill.BackgroundColor3 = GREEN:Lerp(RED, noise)
			mood.Text = if noise < 0.35 then "Zzz..." elseif noise < 0.7 then "hmm?" else "!!"
		end,
	}
end

local function corredor(context: Context): View
	local side: number = context.State.Side
	local shown = 0
	local track = box(context.Indicator, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 32), TRACK)
	local left = box(track, UDim2.new(), UDim2.new(0, 44, 1, 0), TRACK)
	local right = box(track, UDim2.new(1, -44, 0, 0), UDim2.new(0, 44, 1, 0), TRACK)
	arrowIcon(left, "Left")
	arrowIcon(right, "Right")
	box(track, UDim2.new(0.5, -1, 0, 6), UDim2.new(0, 2, 1, -12), Color3.fromRGB(70, 80, 105))
	local runner = critter(track, context, 34)
	runner.ZIndex = 2
	AlienPose.Set(context.Alien, function(base)
		return base + cameraRight() * (shown * SIDE_STEP), 0
	end)
	return {
		OnState = function(state)
			side = state.Side
		end,
		Step = function(_, dt)
			shown += (side - shown) * math.min(1, dt * 8)
			runner.Position = UDim2.fromScale(0.5 + shown * 0.3, 0.5)
			-- Acende o lado que o jogador está puxando.
			left.BackgroundColor3 = if context.Held(2) then CYAN else TRACK
			right.BackgroundColor3 = if context.Held(3) then CYAN else TRACK
		end,
	}
end

local function saltador(context: Context): View
	local hits: number, misses: number = context.State.Hits, context.State.Misses
	local perfects: number = context.State.Perfects
	local arena = box(context.Indicator, UDim2.new(), UDim2.fromScale(0.55, 1), TRACK)
	local pad = box(arena, UDim2.new(0.5, -34, 1, -8), UDim2.fromOffset(68, 6), CYAN)
	pad.ZIndex = 2
	local ball = critter(arena, context, 24)
	ball.ZIndex = 3
	local caption = text(context.Indicator, "Erros", UDim2.new(0.55, 12, 0, 4), UDim2.new(0.45, -12, 0, 16))
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local showErrors = pips(context.Indicator, context.Setup.MaxMisses, UDim2.new(0.55, 18, 0, 32), RED)
	showErrors(misses)

	local home = context.Alien:GetAttribute("Home")
	AlienPose.Set(context.Alien, function(base)
		local height = Minigames.HopHeight(context.Setup, Workspace:GetServerTimeNow())
		local floor = if typeof(home) == "Vector3" then home.Y else base.Y
		return Vector3.new(base.X, floor + height * context.Setup.HopHeight, base.Z), 0
	end)
	return {
		OnState = function(state)
			if state.Hits > hits then
				context.Flash(true, if state.Perfects > perfects then "PERFEITO!" else "BOM!")
			elseif state.Misses > misses then
				context.Flash(false, "ERROU!")
			end
			hits, misses, perfects = state.Hits, state.Misses, state.Perfects
			showErrors(misses)
		end,
		Step = function(now)
			local height = Minigames.HopHeight(context.Setup, now)
			ball.Position = UDim2.new(0.5, 0, 1, -20 - height * 16)
		end,
	}
end

local function brutamontes(context: Context): View
	local jerking = false
	local squeeze = 0
	local wasHeld = false
	local area = box(context.Indicator, UDim2.new(), UDim2.fromScale(1, 1), TRACK)
	-- A corda do quadro repete o cabo do mundo (útil quando o alien está fora da tela).
	local rope = box(area, UDim2.new(0, 34, 0.5, 0), UDim2.new(1, -76, 0, 6), CYAN)
	rope.AnchorPoint = Vector2.new(0, 0.5)
	local hand = dot(area, WHITE, 18)
	hand.Position = UDim2.new(0, 24, 0.5, 0)
	local brute = critter(area, context, 42)
	brute.Position = UDim2.new(1, -26, 0.5, 0)
	AlienPose.Set(context.Alien, function(base)
		if not jerking then
			return base, 0
		end
		local clock = os.clock()
		return base + Vector3.new(math.sin(clock * 31), 0, math.cos(clock * 27)) * 0.8, 0
	end)
	return {
		OnState = function(state)
			jerking = state.Jerking
			context.SetJerking(jerking)
		end,
		Step = function(_, dt)
			local held = context.Held(1)
			if held and not wasHeld then
				squeeze = 1
			end
			wasHeld = held
			squeeze = math.max(0, squeeze - dt * 6)
			-- Com menos movimento o tranco aparece só na corda vermelha.
			local shaking = jerking and not Accessibility.ReducedMotion()
			local shake = if shaking then math.sin(os.clock() * 45) * 4 else 0
			rope.Position = UDim2.new(0, 34, 0.5, shake)
			rope.Size = UDim2.new(1, -76, 0, 6 + squeeze * 6)
			rope.BackgroundColor3 = if jerking then RED else CYAN
			brute.Position = UDim2.new(1, -26 - squeeze * 4, 0.5, -shake)
		end,
	}
end

local function teleportador(context: Context): View
	local state = context.State
	local round = text(context.Indicator, "", UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 18))
	local caption = text(context.Indicator, "Vidas", UDim2.new(0.5, -46, 0, 26), UDim2.fromOffset(46, 16))
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local showLives = pips(context.Indicator, state.Lives, UDim2.new(0.5, 14, 0, 34), GREEN)
	local ghosts: { Frame } = {}
	for index, choice in context.Choices do
		ghosts[index] = critter(choice, context, 54)
		ghosts[index].Visible = false
	end

	-- Ponto onde o alien está piscando agora; nil antes da sequência, 0 na hora de escolher.
	local function showing(now: number): number?
		if now < state.ShowStart then
			return nil
		elseif now >= state.ShowEnd then
			return 0
		end
		local index = 1 + math.floor((now - state.ShowStart) / state.HopSeconds)
		return state.Sequence[math.min(index, #state.Sequence)]
	end

	AlienPose.Set(context.Alien, function(base)
		local spot = showing(Workspace:GetServerTimeNow())
		if spot == nil then
			return base, 0
		elseif spot == 0 then
			return base, 1
		end
		return base + cameraRight() * ((spot - 2) * SIDE_STEP), 0
	end)

	local function showRound()
		round.Text = `Rodada {state.Round} de {context.Setup.Rounds}`
		showLives(state.Lives)
	end
	showRound()

	return {
		OnState = function(new)
			if new.Lives < state.Lives then
				context.Flash(false, "ERROU!")
			elseif new.Round > state.Round then
				context.Flash(true, "ACHOU!")
			end
			state = new
			showRound()
		end,
		Step = function(now)
			local spot = showing(now)
			for index, choice in context.Choices do
				ghosts[index].Visible = spot == index
				choice.Text = if spot == 0 then "?" elseif spot == nil then tostring(index) else ""
				choice.BackgroundColor3 = if spot == 0 then Color3.fromRGB(70, 74, 112) else TRACK
			end
		end,
	}
end

local function flutuante(context: Context): View
	local setup = context.Setup
	local marker: number = context.State.Marker
	-- Recuo de meio marcador: nas pontas ele continua dentro do quadro.
	local gauge = box(context.Indicator, UDim2.fromOffset(14, 6), UDim2.new(1, -28, 0, 36), TRACK)
	local band = box(gauge, UDim2.fromScale(0.5, 0), UDim2.fromScale(setup.HalfWidth * 2, 1), CYAN)
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.BackgroundTransparency = 0.45
	local needle = critter(gauge, context, 32)
	needle.ZIndex = 2
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Parent = needle
	AlienPose.Set(context.Alien, function(base)
		return base + Vector3.new(0, (marker - 0.5) * setup.AlienLift, 0), 0
	end)
	-- Correção pendente em relação ao servidor, aplicada aos poucos para o marcador não pular.
	local correction = 0
	return {
		OnState = function(state)
			-- O cliente prevê o marcador; só corrige quando se afasta do servidor.
			local off = state.Marker - marker
			correction = if math.abs(off) > 0.08 then off * 0.4 else 0
		end,
		Step = function(now, dt)
			local part = correction * math.min(1, dt * 8)
			correction -= part
			if now >= setup.StartedAt then
				local speed = if context.Held(1) then setup.RiseSpeed else -setup.FallSpeed
				marker = math.clamp(marker + speed * dt + part, 0, 1)
			end
			local center = Minigames.BandCenter(setup, now)
			band.Position = UDim2.fromScale(center, 0)
			needle.Position = UDim2.fromScale(marker, 0.5)
			local inside = math.abs(marker - center) <= setup.HalfWidth
			ring.Color = if inside then GREEN else YELLOW
		end,
	}
end

-- Um por comportamento de fuga (Config/Species).
local kinds: { [string]: Kind } = {
	Dorminhoco = {
		Title = "Não acorde: puxe em toques curtos",
		Mode = "hold",
		KeyHint = "Segure e solte: E ou botão do mouse",
		Create = dorminhoco,
	},
	Corredor = {
		Title = "Cabo de guerra: puxe para o lado oposto",
		Mode = "sides",
		KeyHint = "Segure Q (esquerda) ou E (direita)",
		Create = corredor,
	},
	Saltador = {
		Title = "Tempo certo: puxe quando ele tocar o chão",
		Mode = "tap",
		KeyHint = "Aperte E ou clique",
		Create = saltador,
	},
	Brutamontes = {
		Title = "Queda de braço: toque rápido, pare no tranco",
		Mode = "tap",
		KeyHint = "Aperte E ou clique várias vezes",
		Create = brutamontes,
	},
	Teleportador = {
		Title = "Cadê ele? Escolha onde ele parou",
		Mode = "choice",
		KeyHint = "Aperte 1, 2 ou 3, ou clique no quadro",
		Create = teleportador,
	},
	Flutuante = {
		Title = "Equilíbrio: fique na faixa",
		Mode = "hold",
		KeyHint = "Segure E ou o botão do mouse para ir à direita",
		Create = flutuante,
	},
}

return kinds
