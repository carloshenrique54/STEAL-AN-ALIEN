--!strict
-- Efeitos soltos feitos de peças (aparecem iguais no gráfico baixo): clarão, estrelas, pedaços em
-- arco, poeira, anel e coluna de luz. Tudo local, sem colisão e com tempo de vida.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ActionFx = require(ReplicatedStorage.Shared.Logic.ActionFx)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)

local Burst = {}

function Burst.Piece(shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = "ActionFx"
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function show(part: BasePart, seconds: number)
	part.Parent = Workspace
	Debris:AddItem(part, seconds)
end

local function fade(part: BasePart, seconds: number, goal: { [string]: any })
	goal.Transparency = 1
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(part, info, goal):Play()
end

-- Bola de luz que cresce e some.
function Burst.Flash(position: Vector3, color: Color3, size: number, seconds: number)
	local ball = Burst.Piece(Enum.PartType.Ball, Vector3.one * size * 0.5, color, Enum.Material.Neon)
	ball.Position = position
	ball.Transparency = 0.15
	show(ball, seconds)
	local grown = if Accessibility.ReducedMotion() then ball.Size else Vector3.one * size
	fade(ball, seconds, { Size = grown })
end

-- Pedaços jogados em arco, girando e encolhendo.
function Burst.Scatter(
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	count: number,
	size: number,
	speed: number,
	gravity: number,
	seconds: number
)
	if Accessibility.ReducedMotion() then
		return
	end
	local pieces: { { Part: Part, Velocity: Vector3, Spin: Vector3 } } = {}
	local random = Random.new()
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local part = Burst.Piece(Enum.PartType.Block, Vector3.one * size, color, material)
		part.Position = position
		show(part, seconds)
		table.insert(pieces, {
			Part = part,
			Velocity = Vector3.new(
				math.cos(angle) * speed * random:NextNumber(0.35, 0.8),
				speed * random:NextNumber(0.4, 1),
				math.sin(angle) * speed * random:NextNumber(0.35, 0.8)
			),
			Spin = random:NextUnitVector() * 9,
		})
	end
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - started
		if time >= seconds then
			connection:Disconnect()
			return
		end
		local left = 1 - (time / seconds) ^ 2
		for _, piece in pieces do
			local velocity = piece.Velocity
			local x, y, z = ActionFx.Arc(velocity.X, velocity.Y, velocity.Z, gravity, time)
			local turn = piece.Spin * time
			piece.Part.Size = Vector3.one * math.max(size * left, 0.05)
			piece.Part.CFrame = CFrame.new(position + Vector3.new(x, y, z))
				* CFrame.Angles(turn.X, turn.Y, turn.Z)
		end
	end)
end

-- Bolas foscas que incham e somem (areia ou fumaça).
function Burst.Dust(position: Vector3, color: Color3, size: number)
	local random = Random.new()
	local still = Accessibility.ReducedMotion()
	for _ = 1, 5 do
		local offset =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0, 0.6), random:NextNumber(-1, 1))
		local ball =
			Burst.Piece(Enum.PartType.Ball, Vector3.one * size * 0.5, color, Enum.Material.SmoothPlastic)
		ball.Position = position + offset * size * 0.4
		ball.Transparency = 0.2
		show(ball, 0.7)
		fade(ball, 0.7, {
			Size = if still then ball.Size else Vector3.one * size * random:NextNumber(0.9, 1.4),
			Position = if still then ball.Position else position + offset * size + Vector3.new(0, 0.8, 0),
		})
	end
end

-- Anel deitado que se abre no chão.
function Burst.Ring(position: Vector3, color: Color3, radius: number, seconds: number)
	local still = Accessibility.ReducedMotion()
	local count = 18
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local bar =
			Burst.Piece(Enum.PartType.Block, Vector3.new(radius * 0.3, 0.2, 0.35), color, Enum.Material.Neon)
		local from = position + direction * radius * (if still then 1 else 0.25)
		bar.CFrame = CFrame.lookAt(from, from + direction)
		show(bar, seconds)
		fade(bar, seconds, { Position = position + direction * radius })
	end
end

-- Coluna de luz que afina e some.
function Burst.Column(position: Vector3, color: Color3, width: number, height: number, seconds: number)
	local beam =
		Burst.Piece(Enum.PartType.Cylinder, Vector3.new(height, width, width), color, Enum.Material.Neon)
	beam.CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	beam.Transparency = 0.35
	show(beam, seconds)
	local thin = if Accessibility.ReducedMotion() then width else 0.1
	fade(beam, seconds, { Size = Vector3.new(height, thin, thin) })
end

-- Som no ponto, no grupo do jogo.
function Burst.Sound(position: Vector3, id: string, volume: number, pitch: number)
	local holder =
		Burst.Piece(Enum.PartType.Block, Vector3.one * 0.1, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.Position = position
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = 90
	Audio.Add(sound, "Effects")
	sound.Parent = holder
	show(holder, 2)
	sound:Play()
end

return Burst
