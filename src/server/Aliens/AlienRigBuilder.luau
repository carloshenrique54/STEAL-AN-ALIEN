--!strict
-- Monta o corpo da espécie na peça "Alien": uma malha de elipsoide no próprio corpo (achatar e
-- esticar mexe só na malha) e as peças de Logic/AlienRig presas por Motor6D. Peças presas por
-- junta seguem o corpo sozinhas, no mundo e nas costas de um ladrão.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienRig = require(ReplicatedStorage.Shared.Logic.AlienRig)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local AlienPaint = require(ReplicatedStorage.Shared.Visual.AlienPaint)

local SHADES: { [string]: number } = { Skin = 0, Dark = -0.35, Light = 0.45 }
local SOMBER_EYE = Color3.fromRGB(255, 40, 40)

local AlienRigBuilder = {
	Tag = "AlienRig",
}

local function sphere(part: BasePart): SpecialMesh
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return mesh
end

local function vector(values: AlienRig.Vec): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

local function build(body: BasePart, piece: AlienRig.Piece, radius: number, mutationId: string?)
	local part = Instance.new("Part")
	part.Name = piece.Kind
	part.Size = vector(piece.Size) * radius
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Material = if piece.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local shade = SHADES[piece.Color]
	if shade then
		part:SetAttribute("Shade", shade)
	else
		part.Color = Color3.fromHex(piece.Color)
	end
	if mutationId == "Sombrio" and piece.Kind == "Eye" then
		part.Color = SOMBER_EYE
		part.Material = Enum.Material.Neon
	end
	if piece.Shape == "Ellipsoid" then
		sphere(part)
	end
	part:SetAttribute("Index", piece.Index)
	part:SetAttribute("Side", piece.Side)

	local turn = piece.Turn
	local rest = CFrame.new(vector(piece.Offset) * radius)
		* CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
	local joint = Instance.new("Motor6D")
	joint.Name = "Joint"
	joint.Part0 = body
	joint.Part1 = part
	joint.C0 = CFrame.new(vector(piece.Pivot) * radius)
	joint.C1 = rest:Inverse()
	part.CFrame = body.CFrame * joint.C0 * rest
	joint.Parent = part
	part.Parent = body
end

-- O corpo já deve ter tamanho, posição, cor e mutação.
function AlienRigBuilder.Attach(body: BasePart, speciesId: string, mutationId: string?)
	local rig = AlienRig.Get(speciesId)
	local mesh = sphere(body)
	if not rig then
		return
	end
	local radius = body.Size.Y / 2
	mesh.Scale = vector(rig.Body)
	mesh.Offset = Vector3.new(0, rig.Lift * radius, 0)
	body:SetAttribute("Family", Species.ById[speciesId].Rig)
	body:SetAttribute("BodyScale", mesh.Scale)
	body:SetAttribute("Lift", rig.Lift)
	for _, piece in rig.Pieces do
		build(body, piece, radius, mutationId)
	end
	AlienPaint.Skin(body)
	CollectionService:AddTag(body, AlienRigBuilder.Tag)
end

return AlienRigBuilder
