--!strict
-- O que o mercador leva na mão enquanto cuida da loja (Config/ShopRoutines): peças soldadas na mão,
-- só nesta tela. Os orbes do malabarismo ficam soltos no ar e são movidos quadro a quadro.
local InstanceMemory = require(game:GetService("ReplicatedStorage").Shared.Util.InstanceMemory)

type Piece = {
	Shape: Enum.PartType?,
	Size: Vector3,
	-- No espaço do cabo: a origem é a mão e -Z aponta ao longo do objeto.
	At: CFrame,
	Color: string,
	Neon: boolean?,
	Alpha: number?,
}

type Prop = {
	Hand: string?,
	-- Para onde o cabo aponta, no espaço da mão (-Y são os dedos, -Z a frente).
	Along: Vector3,
	Pieces: { Piece },
}

type Held = { Name: string, Parts: { BasePart } }

local DOWN_BACK = Vector3.new(0, -0.9, -0.42)

-- Cilindro deitado ao longo do cabo (o eixo do cilindro do Roblox é o X).
local ALONG = CFrame.Angles(0, math.pi / 2, 0)

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local PROPS: { [string]: Prop } = {
	Hammer = {
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(0.22, 0.22, 1.5), At = at(0, 0, -0.55), Color = "#8A5A34" },
			{ Size = Vector3.new(0.5, 1, 0.55), At = at(0, 0, -1.35), Color = "#555B66" },
		},
	},
	Wrench = {
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(0.16, 0.26, 1.1), At = at(0, 0, -0.4), Color = "#B9C2CE" },
			{ Size = Vector3.new(0.18, 0.28, 0.45), At = at(0, 0.28, -1.05), Color = "#B9C2CE" },
			{ Size = Vector3.new(0.18, 0.28, 0.45), At = at(0, -0.28, -1.05), Color = "#B9C2CE" },
		},
	},
	Junk = {
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(1.5, 0.8, 1), At = at(-0.75, 0, -0.35), Color = "#9A6B4A" },
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.35, 0.95, 0.95),
				At = at(-0.45, 0.5, -0.5),
				Color = "#7D8794",
			},
			{
				Size = Vector3.new(0.2, 0.2, 1.3),
				At = at(-1.2, 0.45, -0.3) * CFrame.Angles(0.5, 0.7, 0),
				Color = "#C9772E",
			},
		},
	},
	Jar = {
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(0.75, 0.75, 0.95), At = at(0, 0, -0.5), Color = "#BDEBFF", Alpha = 0.45 },
			{
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.5,
				At = at(0, 0, -0.45),
				Color = "#7CFF6B",
				Neon = true,
			},
			{ Size = Vector3.new(0.82, 0.82, 0.2), At = at(0, 0, -1.07), Color = "#E8743B" },
		},
	},
	Ladle = {
		Along = Vector3.new(0, -0.83, 0.55),
		Pieces = {
			{ Size = Vector3.new(0.18, 0.18, 2.2), At = at(0, 0, -0.95), Color = "#B9C2CE" },
			{ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.55, At = at(0, 0, -2.1), Color = "#8B96A5" },
		},
	},
	Coin = {
		Along = DOWN_BACK,
		Pieces = {
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.12, 0.48, 0.48),
				At = at(0, 0, -0.4),
				Color = "#FFD54A",
				Neon = true,
			},
		},
	},
	Food = {
		Hand = "LeftHand",
		Along = DOWN_BACK,
		Pieces = {
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.8, 0.6, 0.6),
				At = at(0, 0, -0.35) * ALONG,
				Color = "#FF8FC7",
			},
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.16, 0.66, 0.66),
				At = at(0, 0, -0.8) * ALONG,
				Color = "#FFF1D6",
			},
		},
	},
	Lens = {
		Along = Vector3.new(0, -0.88, -0.47),
		Pieces = {
			{ Size = Vector3.new(0.16, 0.16, 0.75), At = at(0, 0, -0.28), Color = "#3A2A4A" },
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.14, 1, 1),
				At = at(0, 0, -1.1),
				Color = "#D9B65A",
			},
			{
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.18, 0.76, 0.76),
				At = at(0, 0, -1.1),
				Color = "#BDEBFF",
				Alpha = 0.35,
			},
		},
	},
	Cloth = {
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(0.8, 0.18, 0.75), At = at(0, 0, -0.3), Color = "#F4F0E6" },
		},
	},
	Notebook = {
		Hand = "LeftHand",
		Along = DOWN_BACK,
		Pieces = {
			{ Size = Vector3.new(0.9, 0.16, 1.15), At = at(0.2, 0, -0.35), Color = "#6B3FA0" },
			{ Size = Vector3.new(0.76, 0.05, 1), At = at(0.2, 0.11, -0.35), Color = "#FFF8E7" },
		},
	},
}

local ORB_COLORS = { "#B46BFF", "#5CE1FF", "#FFD54A" }

local held: { [Model]: Held } = {}

local ShopProps = {}

local function make(shape: Enum.PartType?, size: Vector3, color: string, neon: boolean?): Part
	local part = Instance.new("Part")
	part.Name = "ShopProp"
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = Color3.fromHex(color)
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	return part
end

local function build(model: Model, name: string): { BasePart }
	local parts: { BasePart } = {}
	if name == "Orbs" then
		local root = model.PrimaryPart
		for _, color in ORB_COLORS do
			local orb = make(Enum.PartType.Ball, Vector3.one * 0.6, color, true)
			orb.Anchored = true
			orb.CFrame = if root then root.CFrame else CFrame.identity
			orb.Parent = model
			table.insert(parts, orb)
		end
		return parts
	end
	local prop = PROPS[name]
	local hand = prop and model:FindFirstChild(prop.Hand or "RightHand")
	if not prop or not hand or not hand:IsA("BasePart") then
		return parts
	end
	local grip = CFrame.new(0, -0.15, 0) * CFrame.lookAt(Vector3.zero, prop.Along.Unit)
	for _, piece in prop.Pieces do
		local part = make(piece.Shape, piece.Size, piece.Color, piece.Neon)
		part.Transparency = piece.Alpha or 0
		local offset = grip * piece.At
		part.CFrame = hand.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = model
		table.insert(parts, part)
	end
	return parts
end

-- Troca o que está na mão (nil = nada).
function ShopProps.Show(model: Model, name: string?)
	local known = held[model]
	if (known and known.Name) == name then
		return
	end
	if known then
		for _, part in known.Parts do
			part:Destroy()
		end
		held[model] = nil
	end
	if name then
		local parts = build(model, name)
		if #parts > 0 then
			held[model] = { Name = name, Parts = parts }
			InstanceMemory.Watch(held, model)
		end
	end
end

-- Os orbes sobem e descem em roda na frente do peito.
function ShopProps.Juggle(model: Model, time: number, lift: number)
	local known = held[model]
	local root = model.PrimaryPart
	if not known or known.Name ~= "Orbs" or not root then
		return
	end
	for index, orb in known.Parts do
		local angle = (time / 1.2 + index / #known.Parts) * 2 * math.pi
		orb.CFrame = root.CFrame
			* CFrame.new(math.cos(angle) * 1.2, lift + 1.1 + math.sin(angle) * 0.95, -1.5)
	end
end

return ShopProps
