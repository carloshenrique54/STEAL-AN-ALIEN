--!strict
-- Muro de uma zona restrita, no estilo de base militar: chapas de metal sobre um pé de concreto,
-- faixa amarela e preta, postes, fiação elétrica em cima (na cor da credencial) e placas de
-- perigo. Nomes usados pelo ZoneService e pelo ZoneFenceController: "Segment" é o que segura o
-- jogador; "Detail", "Wire", "Insulator" e "Plate" são enfeite; nos vãos, "GatePillar",
-- "GateLintel", "GateLamp" e "GateBarrier".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Intrusion = require(ReplicatedStorage.Shared.Config.Intrusion)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local FenceLayout = require(ReplicatedStorage.Shared.Logic.FenceLayout)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local SEGMENT_LENGTH = Intrusion.SegmentLength
local BASE_HEIGHT = 2.6
local PANEL_TOP = Intrusion.Wire.Bottom
local THICKNESS = 1.2
local TOP = 26.5
local BAND_Y = 15.5
local BAND_HEIGHT = 2
local WIRES = Intrusion.Wire.Rows
local POST_SIZE = Vector3.new(1.6, TOP, 2)
-- Mais funda que o pé de concreto (THICKNESS + 1.2).
local GUARD_DEPTH = THICKNESS + 1.5
-- A barreira invisível sobe bem acima da fiação: não se passa por cima nem pulando de um morro,
-- de uma rocha ou da cabeça de outro jogador.
local GUARD_HEIGHT = 70
-- Uma placa de perigo a cada tantos pedaços.
local PLATE_EVERY = 4
-- A placa fica no meio da chapa: entre os dois postes e entre o pé de concreto e a faixa.
local PLATE_SIZE = Vector2.new(9, 4.8)
local PLATE_Y = (BASE_HEIGHT + BAND_Y - BAND_HEIGHT / 2) / 2
local GATE_PILLAR = 4
local GATE_HEIGHT = 30

local CONCRETE = Color3.fromRGB(150, 150, 154)
local PANELS = { Color3.fromRGB(192, 204, 214), Color3.fromRGB(170, 183, 196) }
local STEEL = Color3.fromRGB(104, 116, 132)
local YELLOW = Color3.fromRGB(255, 200, 20)
local BLACK = Color3.fromRGB(28, 28, 32)
local ALARM = Color3.fromRGB(255, 59, 78)
local BARRIER_TRANSPARENCY = 0.78

local FenceBuilder = {}

local function newPart(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = at
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

-- Peça do muro que segura o jogador e o disparo.
local function wall(model: Model, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local part = newPart(model, "Segment", size, at, color)
	part.CanCollide = true
	part.CanQuery = true
	part.Material = material
	return part
end

local function addSign(part: BasePart, text: string, color: Color3, height: number, width: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(width, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 220
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

-- Placa amarela pregada na face de fora.
local function addPlate(model: Model, at: CFrame, width: number)
	local plate = newPart(model, "Plate", Vector3.new(width, PLATE_SIZE.Y, 0.2), at, YELLOW)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Warning"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.6
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = BLACK
	label.Text = "PERIGO\nALTA TENSÃO"
	label.Parent = gui
	gui.Parent = plate
end

-- Quadro no chão no meio de um vão reto entre A e B: X ao longo dele, -Z para fora da zona.
local function spanFrame(ax: number, az: number, bx: number, bz: number): (CFrame, number)
	local middle = Vector3.new((ax + bx) / 2, Plots.GroundY, (az + bz) / 2)
	local along = Vector3.new(bx - ax, 0, bz - az)
	local length = along.Magnitude
	return CFrame.fromMatrix(middle, along / length, Vector3.yAxis), length
end

local function buildSegment(model: Model, segment: FenceLayout.Segment, index: number, wire: Color3): Part
	local frame, length = spanFrame(segment.AX, segment.AZ, segment.BX, segment.BZ)
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end

	wall(
		model,
		Vector3.new(length + 0.4, BASE_HEIGHT, THICKNESS + 1.2),
		at(0, BASE_HEIGHT / 2, 0),
		CONCRETE,
		Enum.Material.Concrete
	)
	local height = PANEL_TOP - BASE_HEIGHT
	local panel = wall(
		model,
		Vector3.new(length + 0.3, height, THICKNESS),
		at(0, BASE_HEIGHT + height / 2, 0),
		PANELS[index % #PANELS + 1],
		Enum.Material.Metal
	)
	panel.CastShadow = true

	-- Faixa de segurança: sai um fio dos dois lados da chapa.
	newPart(
		model,
		"Detail",
		Vector3.new(length + 0.32, BAND_HEIGHT, THICKNESS + 0.12),
		at(0, BAND_Y, 0),
		YELLOW
	)
	for _, side in { -1, 1 } do
		newPart(
			model,
			"Detail",
			Vector3.new(0.9, 1.05, THICKNESS + 0.18),
			at(side * length / 4, BAND_Y, 0) * CFrame.Angles(0, 0, math.rad(35)),
			BLACK
		)
	end

	-- Poste no começo do pedaço, com o isolador da fiação em cima.
	wall(model, POST_SIZE, at(-length / 2, TOP / 2, 0), STEEL, Enum.Material.Metal)
	local insulator = newPart(model, "Insulator", Vector3.new(1, 0.8, 1), at(-length / 2, TOP + 0.4, 0), wire)
	insulator.Material = Enum.Material.Neon

	for _, y in WIRES do
		local line = newPart(model, "Wire", Vector3.new(length, 0.16, 0.16), at(0, y, 0), wire)
		line.Material = Enum.Material.Neon
	end
	-- A rede: arames em V entre os fios.
	local low, high = PANEL_TOP, WIRES[#WIRES]
	for _, side in { -1, 1 } do
		local from = at(side * length / 2, high, 0).Position
		local to = at(0, low, 0).Position
		local strand = newPart(
			model,
			"Wire",
			Vector3.new(0.14, 0.14, (to - from).Magnitude),
			CFrame.lookAt((from + to) / 2, to),
			STEEL
		)
		strand.Material = Enum.Material.Metal
	end

	-- Invisível, liso e na frente de tudo: o boneco encosta nele e não nos ressaltos do pé, que o
	-- Roblox escalaria como escada. Também fecha o vão da fiação. Não conta para o disparo.
	local guard = newPart(
		model,
		"Segment",
		Vector3.new(length + 0.4, GUARD_HEIGHT, GUARD_DEPTH),
		at(0, GUARD_HEIGHT / 2, 0),
		STEEL
	)
	guard.CanCollide = true
	guard.Transparency = 1

	if index % PLATE_EVERY == 2 then
		addPlate(
			model,
			at(0, PLATE_Y, -(THICKNESS / 2 + 0.12)),
			math.min(PLATE_SIZE.X, length - POST_SIZE.X - 2)
		)
	end
	return panel
end

local function buildGate(model: Model, zone: Zones.Zone, gate: FenceLayout.Gate, color: Color3)
	local frame, length = spanFrame(gate.AX, gate.AZ, gate.BX, gate.BZ)
	for _, side in { -1, 1 } do
		local x = side * (length / 2 + GATE_PILLAR / 2)
		local pillar = newPart(
			model,
			"GatePillar",
			Vector3.new(GATE_PILLAR, GATE_HEIGHT, GATE_PILLAR),
			frame * CFrame.new(x, GATE_HEIGHT / 2, 0),
			STEEL
		)
		pillar.CanCollide = true
		pillar.CanQuery = true
		pillar.Material = Enum.Material.Metal
		pillar.CastShadow = true
		-- Anéis amarelos e pretos no pé dos pilares.
		for ring = 1, 6 do
			newPart(
				model,
				"GatePillar",
				Vector3.new(GATE_PILLAR + 0.2, 1.5, GATE_PILLAR + 0.2),
				frame * CFrame.new(x, (ring - 0.5) * 1.5, 0),
				if ring % 2 == 1 then YELLOW else BLACK
			)
		end
		local lamp =
			newPart(model, "GateLamp", Vector3.one * 2, frame * CFrame.new(x, GATE_HEIGHT + 1, 0), ALARM)
		lamp.Shape = Enum.PartType.Ball
		lamp.Material = Enum.Material.Neon
	end
	local lintel = newPart(
		model,
		"GateLintel",
		Vector3.new(length + GATE_PILLAR * 2, 2.2, 2),
		frame * CFrame.new(0, GATE_HEIGHT - 1.1, 0),
		STEEL
	)
	lintel.Material = Enum.Material.Metal
	newPart(
		model,
		"GateLintel",
		Vector3.new(length, 0.7, 2.15),
		frame * CFrame.new(0, GATE_HEIGHT - 1.1, 0),
		YELLOW
	)
	addSign(
		lintel,
		`ÁREA RESTRITA · {zone.CredentialName} ({Format.Number(zone.CredentialCost or 0)})`,
		color,
		4,
		320
	)
	-- A cortina de energia do vão: atravessa-se andando.
	local curtain = GATE_HEIGHT - 2.2
	local barrier = newPart(
		model,
		"GateBarrier",
		Vector3.new(length, curtain, 0.1),
		frame * CFrame.new(0, curtain / 2, 0),
		color
	)
	barrier.Material = Enum.Material.Neon
	barrier.Transparency = BARRIER_TRANSPARENCY
end

function FenceBuilder.Build(zone: Zones.Zone): Model
	local color = Color3.fromHex(zone.FenceColor or "#FFFFFF")
	local model = Instance.new("Model")
	model.Name = zone.Id
	-- Com StreamingEnabled, o muro precisa existir no cliente antes de o jogador chegar.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local fence = FenceLayout.Build(function(angle)
		return Shape.Radius(zone.Outer, angle)
	end, Zones.GateDegrees, Zones.GateWidth, SEGMENT_LENGTH)
	for _, arc in fence.Arcs do
		for index, segment in arc do
			local panel = buildSegment(model, segment, index, color)
			-- Um letreiro no meio de cada trecho entre dois portões.
			if index == math.ceil(#arc / 2) then
				addSign(
					panel,
					`{zone.CredentialName} ({Format.Number(zone.CredentialCost or 0)})`,
					color,
					TOP - 8,
					220
				)
			end
		end
		-- Um poste fecha o fim do trecho, junto ao portão.
		local last = arc[#arc]
		local frame, length = spanFrame(last.AX, last.AZ, last.BX, last.BZ)
		wall(model, POST_SIZE, frame * CFrame.new(length / 2, TOP / 2, 0), STEEL, Enum.Material.Metal)
	end
	for _, gate in fence.Gates do
		buildGate(model, zone, gate, color)
	end
	return model
end

return FenceBuilder
