--!strict
-- Monta o corpo da espécie na peça "Alien": uma malha de elipsoide no próprio corpo (achatar e
-- esticar mexe só na malha) e as peças de Logic/AlienRig presas por Motor6D. Peças presas por
-- junta seguem o corpo sozinhas, no mundo e nas costas de um ladrão.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienMeshTemplates = require(script.Parent.AlienMeshTemplates)
local AlienMeshes = require(ReplicatedStorage.Shared.Config.AlienMeshes)
local AlienRig = require(ReplicatedStorage.Shared.Logic.AlienRig)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local AlienPaint = require(ReplicatedStorage.Shared.Visual.AlienPaint)
local InstanceMemory = require(ReplicatedStorage.Shared.Util.InstanceMemory)

local SHADES: { [string]: number } = { Skin = 0, Dark = -0.35, Light = 0.45 }
local SOMBER_EYE = Color3.fromRGB(255, 40, 40)
local COSMIC_EYE = Color3.fromRGB(90, 240, 255)
-- Mutações que acendem os olhos.
local GLOW_EYES: { [string]: Color3 } = { Sombrio = SOMBER_EYE, Cosmico = COSMIC_EYE }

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

-- Corpos montados por peças enquanto a malha da espécie ainda não tinha chegado.
local waiting: { [BasePart]: { Species: string, Mutation: string? } } = {}

local function loose(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
end

local function connect(body: BasePart, part: BasePart, pivot: Vector3, rest: CFrame)
	local joint = Instance.new("Motor6D")
	joint.Name = "Joint"
	joint.Part0 = body
	joint.Part1 = part
	joint.C0 = CFrame.new(pivot)
	joint.C1 = rest:Inverse()
	part.CFrame = body.CFrame * joint.C0 * rest
	joint.Parent = part
	part.Parent = body
end

-- Olho aceso (Sombrio e Cósmico): a malha do olho é escura e não aceita a cor, então vai um ponto por cima.
local function glowPupil(
	body: BasePart,
	piece: AlienMeshes.Part,
	radius: number,
	hidden: boolean,
	color: Color3
)
	local part = Instance.new("Part")
	part.Name = "Pupil"
	part.Size = Vector3.new(0.13, 0.16, 0.08) * radius
	loose(part)
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = if hidden then 1 else 0
	sphere(part)
	part:SetAttribute("Index", piece.Index)
	part:SetAttribute("Side", piece.Side)
	local pivot = vector(piece.Pivot) * radius
	local front = Vector3.new(0, 0, -piece.Size[3] / 2) * radius
	connect(body, part, pivot, CFrame.new(front))
end

-- A raiz fica invisível (continua sendo o corpo para o resto do jogo e solta as partículas).
local function attachMesh(
	body: BasePart,
	parts: { AlienMeshes.Part },
	copies: { MeshPart },
	mutationId: string?
)
	local radius = body.Size.Y / 2
	body:SetAttribute("Meshed", true)
	body:SetAttribute("SkinTransparency", body.Transparency)
	body.Transparency = 1
	local sleeper = false
	for _, piece in parts do
		sleeper = sleeper or piece.Kind == "Shut"
	end
	body:SetAttribute("Sleeper", sleeper or nil)
	for index, piece in parts do
		local part = copies[index]
		part.Name = piece.Kind
		part.Size = vector(piece.Size) * radius
		loose(part)
		part.Color = if piece.Ink then Color3.fromHex(piece.Ink) else Color3.new(1, 1, 1)
		part.Material = if piece.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if piece.Opacity then
			part.Transparency = piece.Opacity
			part:SetAttribute("Opacity", piece.Opacity)
		end
		-- Dorminhoco nasce dormindo; o cliente abre os olhos.
		if sleeper and piece.Kind == "Eye" then
			part.Transparency = 1
		end
		local glow = if mutationId then GLOW_EYES[mutationId] else nil
		if glow and piece.Kind == "Shut" then
			part.Color = glow
			part.Material = Enum.Material.Neon
		end
		part:SetAttribute("Index", piece.Index)
		part:SetAttribute("Side", piece.Side)
		if piece.Skin then
			part:SetAttribute("Tinted", true)
		end
		local pivot = vector(piece.Pivot) * radius
		-- As malhas saem do importador viradas para +Z.
		local rest = CFrame.new(vector(piece.Center) * radius - pivot) * CFrame.Angles(0, math.pi, 0)
		connect(body, part, pivot, rest)
		if glow and piece.Kind == "Eye" then
			glowPupil(body, piece, radius, sleeper, glow)
		end
	end
end

local function build(body: BasePart, piece: AlienRig.Piece, radius: number, mutationId: string?)
	local part = Instance.new("Part")
	part.Name = piece.Kind
	part.Size = vector(piece.Size) * radius
	loose(part)
	part.Material = if piece.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local shade = SHADES[piece.Color]
	if shade then
		part:SetAttribute("Shade", shade)
	else
		part.Color = Color3.fromHex(piece.Color)
	end
	local glow = if mutationId then GLOW_EYES[mutationId] else nil
	if glow and piece.Kind == "Eye" then
		part.Color = glow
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
	connect(body, part, vector(piece.Pivot) * radius, rest)
end

-- O corpo já deve ter tamanho, posição, cor e mutação.
function AlienRigBuilder.Attach(body: BasePart, speciesId: string, mutationId: string?)
	body:SetAttribute("Family", Species.ById[speciesId].Rig)
	local parts = AlienMeshes[speciesId]
	if parts then
		local copies = AlienMeshTemplates.Clone(speciesId, mutationId ~= nil and mutationId ~= "Gigante")
		if copies then
			attachMesh(body, parts, copies, mutationId)
			AlienPaint.Skin(body)
			CollectionService:AddTag(body, AlienRigBuilder.Tag)
			return
		end
		waiting[body] = { Species = speciesId, Mutation = mutationId }
		InstanceMemory.Watch(waiting, body)
	end
	local rig = AlienRig.Get(speciesId)
	local mesh = sphere(body)
	if not rig then
		return
	end
	local radius = body.Size.Y / 2
	mesh.Scale = vector(rig.Body)
	mesh.Offset = Vector3.new(0, rig.Lift * radius, 0)
	body:SetAttribute("BodyScale", mesh.Scale)
	body:SetAttribute("Lift", rig.Lift)
	for _, piece in rig.Pieces do
		build(body, piece, radius, mutationId)
	end
	AlienPaint.Skin(body)
	CollectionService:AddTag(body, AlienRigBuilder.Tag)
end

AlienMeshTemplates.OnReady(function(speciesId: string)
	for body, wanted in table.clone(waiting) do
		if wanted.Species ~= speciesId then
			continue
		end
		waiting[body] = nil
		-- Mutado nesse meio tempo ou já descartado.
		if not body.Parent or body:GetAttribute("Mutation") ~= wanted.Mutation then
			continue
		end
		CollectionService:RemoveTag(body, AlienRigBuilder.Tag)
		for _, child in body:GetChildren() do
			if child:IsA("SpecialMesh") or child:FindFirstChildOfClass("Motor6D") then
				child:Destroy()
			end
		end
		AlienRigBuilder.Attach(body, speciesId, wanted.Mutation)
	end
end)

return AlienRigBuilder
