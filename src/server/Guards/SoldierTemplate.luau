--!strict
-- Monta o soldado da zona restrita: um personagem R15 do próprio Roblox vestido com roupa e
-- capacete do catálogo (Config/Intrusion.Outfit), jetpack nas costas e rifle na mão. O modelo fica
-- no ReplicatedStorage e cada cliente clona (client/Guards/Soldier). Só a raiz é ancorada, para as
-- juntas animarem, e o pivô fica nos pés.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Intrusion)

local SKIN = Color3.fromRGB(234, 184, 146)
-- Cores por baixo da roupa: se o catálogo falhar, o soldado continua fardado.
local UNIFORM = Color3.fromRGB(78, 92, 62)
local BOOTS = Color3.fromRGB(38, 36, 34)
local METAL = Color3.fromRGB(62, 68, 80)
local TIP = Color3.fromRGB(0, 229, 255)
local FIRE = Color3.fromRGB(255, 150, 40)

local ATTEMPTS = 5
local RETRY_SECONDS = 4
-- A partir desta tentativa monta sem os itens do catálogo.
local PLAIN_FROM = 3

local SoldierTemplate = {}

local function bodyColor(name: string): Color3
	if name == "Head" or string.find(name, "Hand") then
		return SKIN
	elseif string.find(name, "Foot") then
		return BOOTS
	end
	return UNIFORM
end

local function loosen(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

-- Peça de equipamento presa a uma parte do corpo.
local function strap(
	model: Model,
	limb: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = limb.CFrame * offset
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	loosen(part)
	local weld = Instance.new("Weld")
	weld.Part0 = limb
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = model
	return part
end

local function emitter(parent: BasePart, texture: string, color: Color3, size: number, life: number)
	local new = Instance.new("ParticleEmitter")
	new.Texture = texture
	new.Color = ColorSequence.new(color)
	new.Size = NumberSequence.new(size, 0)
	new.Transparency = NumberSequence.new(0.2, 1)
	new.Lifetime = NumberRange.new(life * 0.7, life)
	new.Speed = NumberRange.new(9, 13)
	new.SpreadAngle = Vector2.new(9, 9)
	new.Rate = 40
	new.EmissionDirection = Enum.NormalId.Bottom
	new.Enabled = false
	new.Parent = parent
end

-- Jetpack nas costas (a malha do equipamento do Roblox, sem os scripts dele) e as duas chamas,
-- apagadas até o cliente ligar.
local function jetpack(model: Model, chest: BasePart)
	local outfit = Config.Jetpack
	local back = CFrame.new(0, 0, chest.Size.Z / 2 + 0.55)
	local pack = strap(model, chest, "Jetpack", Vector3.new(1.2, 2, 0.8), back, METAL)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = outfit.Mesh
	mesh.TextureId = outfit.Texture
	mesh.Parent = pack
	for _, side in { -1, 1 } do
		local flame = strap(
			model,
			chest,
			"Flame",
			Vector3.new(0.34, 1.1, 0.34),
			back * CFrame.new(side * 0.45, -1.7, 0.2),
			FIRE,
			Enum.Material.Neon
		)
		flame.Transparency = 1
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = flame
		emitter(flame, "rbxasset://textures/particles/fire_main.dds", FIRE, 1.1, 0.25)
		emitter(
			flame,
			"rbxasset://textures/particles/smoke_main.dds",
			Color3.fromRGB(200, 200, 205),
			1.8,
			0.7
		)
	end
end

-- Rifle na mão direita, no encaixe que o Roblox usa para ferramentas: -Z para a frente.
local function rifle(model: Model, hand: BasePart)
	local attachment = hand:FindFirstChild("RightGripAttachment")
	local grip = if attachment and attachment:IsA("Attachment")
		then attachment.CFrame
		else CFrame.new(0, -hand.Size.Y / 2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local function piece(name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material?)
		strap(model, hand, name, size, grip * CFrame.new(at), color, material)
	end
	piece("Gun", Vector3.new(0.36, 0.5, 2.2), Vector3.new(0, 0.35, -0.55), METAL, Enum.Material.Metal)
	piece("Barrel", Vector3.new(0.18, 0.18, 1.2), Vector3.new(0, 0.45, -2.2), BOOTS)
	piece("Muzzle", Vector3.new(0.2, 0.2, 0.2), Vector3.new(0, 0.45, -2.85), TIP, Enum.Material.Neon)
	piece("Stock", Vector3.new(0.3, 0.58, 0.7), Vector3.new(0, 0.22, 0.85), BOOTS)
	piece("Magazine", Vector3.new(0.28, 0.7, 0.38), Vector3.new(0, -0.15, -0.85), BOOTS)
	piece("Handle", Vector3.new(0.28, 0.55, 0.3), Vector3.new(0, -0.05, 0), BOOTS)
	piece("Scope", Vector3.new(0.2, 0.2, 0.8), Vector3.new(0, 0.72, -0.5), BOOTS)
end

local function describe(dressed: boolean): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = SKIN
	description.TorsoColor = UNIFORM
	description.LeftArmColor = SKIN
	description.RightArmColor = SKIN
	description.LeftLegColor = UNIFORM
	description.RightLegColor = UNIFORM
	description.HeightScale = Config.RigScale
	description.WidthScale = Config.RigScale
	description.DepthScale = Config.RigScale
	description.HeadScale = 1
	if dressed then
		description.Shirt = Config.Outfit.Shirt
		description.Pants = Config.Outfit.Pants
		description.HatAccessory = tostring(Config.Outfit.Helmet)
	end
	return description
end

local function build(dressed: boolean): Model
	local model = Players:CreateHumanoidModelFromDescriptionAsync(describe(dressed), Enum.HumanoidRigType.R15)
	model.Name = Config.Rig
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local function limb(name: string): BasePart
		local part = model:FindFirstChild(name)
		assert(part and part:IsA("BasePart"), `o personagem veio sem {name}`)
		return part
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("BodyColors") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			loosen(item)
			item.Anchored = item == root
			-- A peça de um acessório tem textura própria: só o corpo é pintado.
			if item.Parent == model then
				-- Sem camisa, o braço também precisa parecer fardado.
				local sleeve = not dressed and string.find(item.Name, "Arm") ~= nil
				local skin = string.find(item.Name, "Arm") ~= nil and not sleeve
				item.Color = if skin then SKIN else bodyColor(item.Name)
			end
		end
	end
	-- Sem a máquina de estados o Humanoid não tenta andar nem cair sozinho.
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	jetpack(model, limb("UpperTorso"))
	rifle(model, limb("RightHand"))
	root.PivotOffset = CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2), 0)
	model.PrimaryPart = root
	return model
end

-- Cria o modelo uma vez por servidor. Pode demorar (o Roblox baixa o personagem): até ficar
-- pronto, o cliente usa o soldado de blocos.
function SoldierTemplate.Publish()
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(build, attempt < PLAIN_FROM)
		if ok then
			local model = result :: Model
			model.Parent = ReplicatedStorage
			return
		end
		warn(`SoldierTemplate: tentativa {attempt} falhou: {result}`)
		task.wait(RETRY_SECONDS)
	end
end

return SoldierTemplate
