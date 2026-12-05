--!strict
-- O facho da ferramenta de captura no puxão (só visual, local do cliente). Cada ferramenta tem o
-- seu (cores em Config/Loadout): o Arpão é um cabo de energia com pulsos e garra no alien; o
-- Aspirador, um redemoinho que suga; o Raio Trator, um cone com anéis. Em todas o facho fica
-- vermelho e treme nos trancos. As formas são peças, para aparecer igual no gráfico baixo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local CableShape = require(ReplicatedStorage.Shared.Logic.CableShape)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Burst = require(script.Parent.Burst)

local JERK = Color3.fromRGB(255, 60, 60)
local WHITE = Color3.new(1, 1, 1)
local SHAKE = 0.7

export type Cable = {
	SetJerking: (self: Cable, jerking: boolean) -> (),
	Step: (self: Cable, now: number) -> (),
	Destroy: (self: Cable) -> (),
}

-- Desenha um quadro: ponta na ferramenta, direção até o alien, distância e relógio.
type Draw = (from: CFrame, length: number, time: number) -> ()

type Kit = {
	Beam: (width0: number, width1: number, transparency: number, color: Color3) -> (),
	Part: (shape: Enum.PartType, size: Vector3, color: Color3, transparency: number) -> Part,
}

-- Anel de blocos, posicionado a cada quadro.
local function ring(
	kit: Kit,
	count: number,
	color: Color3,
	transparency: number
): (CFrame, number, number) -> ()
	local bars: { Part } = {}
	for index = 1, count do
		bars[index] = kit.Part(Enum.PartType.Block, Vector3.one * 0.2, color, transparency)
	end
	return function(center: CFrame, radius: number, thickness: number)
		local size = Vector3.new(radius * math.pi * 2 / count * 0.9, thickness, thickness)
		for index, bar in bars do
			local angle = index / count * math.pi * 2
			bar.Size = size
			bar.CFrame = center * CFrame.Angles(0, 0, angle) * CFrame.new(0, radius, 0)
		end
	end
end

-- Cabo de energia: miolo claro, brilho em volta, pulsos indo até a ferramenta e garra no alien.
local function harpoon(kit: Kit, color: Color3): Draw
	kit.Beam(0.14, 0.14, 0, color:Lerp(WHITE, 0.7))
	kit.Beam(0.55, 0.55, 0.55, color)
	local pulses: { Part } = {}
	for index = 1, 5 do
		pulses[index] = kit.Part(Enum.PartType.Ball, Vector3.one * 0.5, color, 0)
	end
	local muzzle = kit.Part(Enum.PartType.Ball, Vector3.one * 0.6, color, 0.25)
	local claws: { Part } = {}
	for index = 1, 3 do
		claws[index] = kit.Part(Enum.PartType.Block, Vector3.new(0.22, 0.22, 1.1), color, 0)
	end
	return function(from, length, time)
		for index, pulse in pulses do
			local along = CableShape.Travel(index, #pulses, time, 1.3)
			pulse.CFrame = from * CFrame.new(0, 0, -length * (1 - along))
		end
		muzzle.CFrame = from
		muzzle.Size = Vector3.one * (0.6 + math.sin(time * 12) * 0.12)
		local tip = from * CFrame.new(0, 0, -length + 0.5)
		for index, claw in claws do
			claw.CFrame = tip
				* CFrame.Angles(0, 0, index / #claws * math.pi * 2 + time * 1.5)
				* CFrame.new(0, 0.75, 0)
				* CFrame.Angles(math.rad(-38), 0, 0)
		end
	end
end

-- Redemoinho: ar em espiral, largo no alien e fino no bocal, sendo sugado.
local function vacuum(kit: Kit, color: Color3): Draw
	kit.Beam(0.35, 2.4, 0.72, color)
	local puffs: { Part } = {}
	for index = 1, 30 do
		puffs[index] = kit.Part(Enum.PartType.Ball, Vector3.one * 0.3, color, 0.1)
	end
	local mouth = ring(kit, 10, color, 0.2)
	return function(from, length, time)
		for index, puff in puffs do
			local arm = index % 3
			local along = CableShape.Travel(math.ceil(index / 3), #puffs / 3, time, 0.9)
			-- 1 no alien, 0 no bocal.
			local far = 1 - along
			local angle = CableShape.Swirl(arm, 3, far, 2.2, time * 9)
			local radius = 0.25 + far * 1.5
			puff.Size = Vector3.one * (0.18 + far * 0.38)
			puff.CFrame = from * CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, -length * far)
		end
		mouth(from * CFrame.Angles(0, 0, time * 7), 0.55, 0.14)
	end
end

-- Cone de luz com anéis descendo até o bocal e um halo prendendo o alien.
local function tractor(kit: Kit, color: Color3): Draw
	kit.Beam(0.6, 2.8, 0.7, color)
	kit.Beam(0.18, 0.5, 0.2, color:Lerp(WHITE, 0.6))
	local rings = {}
	for index = 1, 4 do
		rings[index] = ring(kit, 12, color, 0.1)
	end
	local halo = ring(kit, 14, color:Lerp(WHITE, 0.35), 0)
	local crown = ring(kit, 14, color, 0.35)
	return function(from, length, time)
		for index, draw in rings do
			local far = 1 - CableShape.Travel(index, #rings, time, 0.7)
			draw(from * CFrame.new(0, 0, -length * far), 0.4 + far * 1.2, 0.16)
		end
		local center = from * CFrame.new(0, 0, -length)
		local target = CFrame.new(center.Position)
		local flat = CFrame.Angles(math.pi / 2, 0, 0)
		local bob = math.sin(time * 4) * 0.7
		halo(target * CFrame.new(0, bob, 0) * flat * CFrame.Angles(0, 0, time * 3), 2, 0.2)
		crown(target * CFrame.new(0, -bob, 0) * flat * CFrame.Angles(0, 0, -time * 3), 1.6, 0.14)
	end
end

local STYLES: { [string]: (Kit, Color3) -> Draw } = {
	Harpoon = harpoon,
	Vacuum = vacuum,
	Tractor = tractor,
}

local Cable = {}

function Cable.new(fromPart: BasePart, toPart: BasePart, toolId: string?): Cable
	local tool = Loadout.ToolById[toolId or ""] or Loadout.ToolById[Loadout.Default.Tool]
	local style = tool.Cable
	local main = Color3.fromHex(style.Color)

	local start = Instance.new("Attachment")
	start.Name = "CableStart"
	start.Parent = fromPart
	local finish = Instance.new("Attachment")
	finish.Name = "CableEnd"
	finish.Parent = toPart

	local beams: { { Beam: Beam, Color: ColorSequence, Transparency: NumberSequence } } = {}
	local parts: { { Part: Part, Color: Color3, Transparency: number } } = {}
	local kit: Kit = {
		Beam = function(width0, width1, transparency, color)
			local beam = Instance.new("Beam")
			beam.Name = "Cable"
			beam.Attachment0 = start
			beam.Attachment1 = finish
			beam.FaceCamera = true
			beam.Segments = 20
			beam.Width0 = width0
			beam.Width1 = width1
			beam.Color = ColorSequence.new(color)
			beam.Transparency = NumberSequence.new(transparency)
			beam.LightEmission = 1
			beam.Parent = fromPart
			table.insert(beams, { Beam = beam, Color = beam.Color, Transparency = beam.Transparency })
		end,
		Part = function(shape, size, color, transparency)
			local part = Burst.Piece(shape, size, color, Enum.Material.Neon)
			part.Transparency = transparency
			table.insert(parts, { Part = part, Color = color, Transparency = transparency })
			return part
		end,
	}
	local build: (Kit, Color3) -> Draw = STYLES[tool.Id] or STYLES.Harpoon
	local draw = build(kit, main)

	local jerking = false
	local started = os.clock()

	local function frame(now: number)
		local origin, target = start.WorldPosition, finish.WorldPosition
		local length = (target - origin).Magnitude
		if length < 0.1 then
			return
		end
		-- Com menos movimento as peças ficam paradas ao longo do facho.
		local time = if Accessibility.ReducedMotion() then 0 else now - started
		local aim = CFrame.lookAt(origin, target)
		draw(aim, length, time)
		if jerking then
			for index, entry in parts do
				local wave = now * 50 + index * 2.4
				entry.Part.CFrame += aim.RightVector * math.sin(wave) * SHAKE + aim.UpVector * math.cos(
					wave * 1.3
				) * SHAKE
			end
		end
	end

	local self = {}

	function self.SetJerking(_: Cable, value: boolean)
		jerking = value
		for _, entry in beams do
			entry.Beam.Color = if value then ColorSequence.new(JERK) else entry.Color
			-- No tranco o facho fica mais opaco: o vermelho não pode passar batido.
			entry.Beam.Transparency = if value then NumberSequence.new(0.1) else entry.Transparency
			if not value then
				entry.Beam.CurveSize0 = 0
				entry.Beam.CurveSize1 = 0
			end
		end
		for _, entry in parts do
			entry.Part.Color = if value then JERK else entry.Color
			entry.Part.Transparency = if value then 0 else entry.Transparency
		end
	end

	function self.Step(_: Cable, now: number)
		if jerking then
			for _, entry in beams do
				entry.Beam.CurveSize0 = math.sin(now * 45) * 2.5
				entry.Beam.CurveSize1 = math.cos(now * 38) * 2.5
			end
		end
		frame(now)
	end

	function self.Destroy(_: Cable)
		for _, entry in beams do
			entry.Beam:Destroy()
		end
		for _, entry in parts do
			entry.Part:Destroy()
		end
		start:Destroy()
		finish:Destroy()
	end

	frame(started)
	for _, entry in parts do
		entry.Part.Parent = Workspace
	end

	return self :: Cable
end

return Cable
