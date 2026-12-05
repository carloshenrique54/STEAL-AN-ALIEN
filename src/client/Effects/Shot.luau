--!strict
-- O disparo saindo da ferramenta: clarão na ponta e um projétil de peças que voa até o alvo, com
-- forma própria por ferramenta e a cor do cabo dela (só visual, local do cliente).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.ActionFx)
local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local ActionFx = require(ReplicatedStorage.Shared.Logic.ActionFx)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Burst = require(script.Parent.Burst)

-- Peça do projétil: onde fica em relação ao centro dele (frente = -Z).
type Piece = { Part: Part, Offset: CFrame, Size: Vector3 }

local Shot = {}

local function piece(list: { Piece }, shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3)
	local part = Burst.Piece(shape, size, color, Enum.Material.Neon)
	table.insert(list, { Part = part, Offset = offset, Size = size })
end

-- Anel de blocos no plano de frente para o voo.
local function ring(list: { Piece }, radius: number, depth: number, thickness: number, color: Color3)
	local count = 10
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local offset = CFrame.new(0, 0, depth) * CFrame.Angles(0, 0, angle) * CFrame.new(0, radius, 0)
		local length = radius * math.pi * 2 / count
		piece(list, Enum.PartType.Block, Vector3.new(length, thickness, thickness), offset, color)
	end
end

local function build(toolId: string, color: Color3): { Piece }
	local list: { Piece } = {}
	local identity = CFrame.new()
	if toolId == "Vacuum" then
		ring(list, 0.45, 0, 0.18, color)
		ring(list, 0.75, 0.9, 0.16, color)
		ring(list, 1.05, 1.8, 0.14, color)
	elseif toolId == "Tractor" then
		ring(list, 0.85, 0, 0.3, color)
		piece(list, Enum.PartType.Ball, Vector3.one * 0.55, identity, color)
	else
		-- Ponta de arpão: haste, bico e duas farpas.
		piece(list, Enum.PartType.Block, Vector3.new(0.2, 0.2, 1.8), CFrame.new(0, 0, 0.5), color)
		piece(list, Enum.PartType.Ball, Vector3.one * 0.5, CFrame.new(0, 0, -0.5), color)
		for _, side in { -1, 1 } do
			local barb = CFrame.new(side * 0.32, 0, -0.1) * CFrame.Angles(0, side * math.rad(35), 0)
			piece(list, Enum.PartType.Block, Vector3.new(0.18, 0.18, 0.85), barb, color)
		end
	end
	return list
end

local function destroy(list: { Piece })
	for _, entry in list do
		entry.Part:Destroy()
	end
end

-- Dispara de `from` até `to`; `arrive` roda quando o projétil chega.
function Shot.Fire(toolId: string, from: Vector3, to: Vector3, arrive: () -> ())
	local tool = Loadout.ToolById[toolId] or Loadout.ToolById[Loadout.Default.Tool]
	local color = Color3.fromHex(tool.Cable.Color)
	local settings = Config.Shot
	Burst.Flash(from, color, 1.8, 0.16)
	Burst.Sound(from, settings.Sound, settings.Volume, settings.Pitch)
	local distance = (to - from).Magnitude
	if distance < 0.5 then
		arrive()
		return
	end
	local aim = CFrame.lookAt(from, to)

	if Accessibility.ReducedMotion() then
		local line =
			Burst.Piece(Enum.PartType.Block, Vector3.new(0.15, 0.15, distance), color, Enum.Material.Neon)
		line.CFrame = aim * CFrame.new(0, 0, -distance / 2)
		line.Transparency = 0.3
		line.Parent = Workspace
		task.delay(settings.StillSeconds, function()
			line:Destroy()
			arrive()
		end)
		return
	end

	local list = build(tool.Id, color)
	local seconds = ActionFx.FlightSeconds(settings, distance)
	local started = os.clock()
	local function place(part: number)
		local base = aim * CFrame.new(0, 0, -distance * part)
		for _, entry in list do
			entry.Part.CFrame = base * entry.Offset
		end
	end
	place(0)
	for _, entry in list do
		entry.Part.Parent = Workspace
	end
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local part = (os.clock() - started) / seconds
		if part >= 1 then
			connection:Disconnect()
			destroy(list)
			arrive()
			return
		end
		place(part)
	end)
end

return Shot
