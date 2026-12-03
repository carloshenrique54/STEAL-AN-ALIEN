--!strict
-- O desenho de cada minigame de captura: o indicador sob a barra e o que o alien faz no mundo.
-- As regras ficam em shared/Logic/Minigames (o servidor decide); os comandos, no
-- MinigameController. Nada aqui avisa a hora de agir: quem mostra é o próprio alien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Minigames = require(ReplicatedStorage.Shared.Logic.Minigames)
local AlienPose = require(script.Parent.Parent.State.AlienPose)

export type Mode = "hold" | "tap" | "sides" | "choice"

export type Context = {
	Setup: { [string]: any },
	State: { [string]: any },
	-- Área livre sob a barra de captura.
	Indicator: Frame,
	Alien: BasePart,
	-- Os três botões de ponto (só no modo "choice").
	Choices: { TextButton },
	Held: (code: number) -> boolean,
	SetJerking: (jerking: boolean) -> (),
	-- Pisca a barra: verde para acerto, vermelho para erro.
	Flash: (good: boolean) -> (),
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

local PANEL = Color3.fromRGB(20, 24, 36)
local CYAN = Color3.fromRGB(0, 229, 255)
local GREEN = Color3.fromRGB(90, 230, 120)
local RED = Color3.fromRGB(255, 70, 70)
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
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = content
	label.Parent = parent
	return label
end

local function cameraRight(): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector3.xAxis
	end
	local flat = camera.CFrame.RightVector * Vector3.new(1, 0, 1)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis
end

local function dorminhoco(context: Context): View
	local noise: number = context.State.Noise
	text(context.Indicator, "Barulho", UDim2.new(), UDim2.new(1, 0, 0, 14))
	local track = box(context.Indicator, UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 14), PANEL)
	local fill = box(track, UDim2.new(), UDim2.fromScale(0, 1), GREEN)
	AlienPose.Set(context.Alien, function(base)
		local clock = os.clock()
		return base + Vector3.new(math.sin(clock * 40) * noise * 0.7, math.sin(clock * 2) * 0.2, 0), 0
	end)
	return {
		OnState = function(state)
			noise += (state.Noise - noise) * 0.2
		end,
		Step = function(_, dt)
			local change = if context.Held(1)
				then dt / context.Setup.NoiseRiseSeconds
				else -dt / context.Setup.NoiseFallSeconds
			noise = math.clamp(noise + change, 0, 1)
			fill.Size = UDim2.fromScale(noise, 1)
			fill.BackgroundColor3 = GREEN:Lerp(RED, noise)
		end,
	}
end

local function corredor(context: Context): View
	local side: number = context.State.Side
	local shown = 0
	local track = box(context.Indicator, UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 8), PANEL)
	local runner = dot(track, context.Alien.Color, 24)
	AlienPose.Set(context.Alien, function(base)
		return base + cameraRight() * (shown * SIDE_STEP), 0
	end)
	return {
		OnState = function(state)
			side = state.Side
		end,
		Step = function(_, dt)
			shown += (side - shown) * math.min(1, dt * 8)
			runner.Position = UDim2.fromScale(0.5 + shown * 0.4, 0.5)
		end,
	}
end

local function saltador(context: Context): View
	local hits: number, misses: number = context.State.Hits, context.State.Misses
	box(context.Indicator, UDim2.new(0.5, -40, 1, -4), UDim2.fromOffset(80, 4), CYAN)
	local ball = dot(context.Indicator, context.Alien.Color, 14)
	local errors = text(context.Indicator, "", UDim2.new(0.5, 48, 0, 8), UDim2.new(0.5, -48, 0, 20))
	errors.TextXAlignment = Enum.TextXAlignment.Left
	local function showErrors()
		errors.Text = `Erros {misses}/{context.Setup.MaxMisses}`
	end
	showErrors()

	local home = context.Alien:GetAttribute("Home")
	AlienPose.Set(context.Alien, function(base)
		local height = Minigames.HopHeight(context.Setup, Workspace:GetServerTimeNow())
		local floor = if typeof(home) == "Vector3" then home.Y else base.Y
		return Vector3.new(base.X, floor + height * context.Setup.HopHeight, base.Z), 0
	end)
	return {
		OnState = function(state)
			if state.Hits > hits then
				context.Flash(true)
			elseif state.Misses > misses then
				context.Flash(false)
			end
			hits, misses = state.Hits, state.Misses
			showErrors()
		end,
		Step = function(now)
			local height = Minigames.HopHeight(context.Setup, now)
			ball.Position = UDim2.new(0.5, 0, 1, -11 - height * 24)
		end,
	}
end

local function brutamontes(context: Context): View
	local jerking = false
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
		Step = function() end,
	}
end

local function teleportador(context: Context): View
	local state = context.State
	local lives = text(context.Indicator, "", UDim2.new(), UDim2.new(1, 0, 0, 18))
	local ghosts: { Frame } = {}
	for index, choice in context.Choices do
		ghosts[index] = dot(choice, context.Alien.Color, 40)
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

	local function showLives()
		lives.Text = `Vidas: {state.Lives} · Rodada {state.Round}`
	end
	showLives()

	return {
		OnState = function(new)
			if new.Lives < state.Lives then
				context.Flash(false)
			elseif new.Round > state.Round then
				context.Flash(true)
			end
			state = new
			showLives()
		end,
		Step = function(now)
			local spot = showing(now)
			for index, choice in context.Choices do
				ghosts[index].Visible = spot == index
				choice.Text = if spot == 0 then "?" elseif spot == nil then tostring(index) else ""
			end
		end,
	}
end

local function flutuante(context: Context): View
	local setup = context.Setup
	local marker: number = context.State.Marker
	local gauge = box(context.Indicator, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 24), PANEL)
	local band = box(gauge, UDim2.fromScale(0.5, 0), UDim2.fromScale(setup.HalfWidth * 2, 1), CYAN)
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.BackgroundTransparency = 0.45
	local needle = box(gauge, UDim2.fromScale(0.5, -0.15), UDim2.new(0, 7, 1.3, 0), Color3.new(1, 1, 1))
	needle.AnchorPoint = Vector2.new(0.5, 0)
	AlienPose.Set(context.Alien, function(base)
		return base + Vector3.new(0, (marker - 0.5) * setup.AlienLift, 0), 0
	end)
	return {
		OnState = function(state)
			-- O cliente prevê o marcador; só corrige quando se afasta do servidor.
			local off = state.Marker - marker
			if math.abs(off) > 0.08 then
				marker += off * 0.4
			end
		end,
		Step = function(now, dt)
			local speed = if context.Held(1) then setup.RiseSpeed else -setup.FallSpeed
			marker = math.clamp(marker + speed * dt, 0, 1)
			local center = Minigames.BandCenter(setup, now)
			band.Position = UDim2.fromScale(center, 0)
			needle.Position = UDim2.fromScale(marker, -0.15)
			needle.BackgroundColor3 = if math.abs(marker - center) <= setup.HalfWidth then GREEN else RED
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
		Title = "Equilíbrio: deixe o marcador na faixa",
		Mode = "hold",
		KeyHint = "Segure E ou o botão do mouse para subir",
		Create = flutuante,
	},
}

return kinds
