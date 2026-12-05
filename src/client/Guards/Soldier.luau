--!strict
-- Soldado da zona restrita no cliente: clona o personagem R15 que o servidor monta
-- (server/Guards/SoldierTemplate) e cuida das animações. Só enfeite: não colide, não barra o Arpão
-- e nada o atinge. O pivô fica nos pés, olhando para -Z.
-- Enquanto o personagem não chegou (ou se o Roblox não conseguiu montá-lo), sai um boneco de blocos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Intrusion)

local UNIFORM = Color3.fromRGB(98, 118, 74)
local DARK = Color3.fromRGB(54, 64, 46)
local SKIN = Color3.fromRGB(234, 184, 146)
local METAL = Color3.fromRGB(62, 68, 80)
local TIP = Color3.fromRGB(0, 229, 255)

local FADE_SECONDS = 0.15

local Soldier = {}

local function block(
	model: Model,
	name: string,
	size: Vector3,
	at: Vector3,
	color: Color3,
	material: Enum.Material?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
end

local function standIn(): Model
	local model = Instance.new("Model")
	model.Name = "Soldier"
	for _, side in { -1, 1 } do
		block(model, "Leg", Vector3.new(0.9, 2.2, 0.9), Vector3.new(side * 0.55, 1.1, 0), DARK)
		block(model, "Arm", Vector3.new(0.7, 0.7, 1.7), Vector3.new(side * 1.35, 3.8, -0.8), UNIFORM)
	end
	block(model, "Torso", Vector3.new(2, 2.2, 1.1), Vector3.new(0, 3.3, 0), UNIFORM)
	block(model, "Head", Vector3.new(1.3, 1.2, 1.3), Vector3.new(0, 5, 0), SKIN)
	block(model, "Helmet", Vector3.new(1.7, 0.7, 1.7), Vector3.new(0, 5.7, 0), DARK)
	block(model, "Gun", Vector3.new(0.5, 0.6, 2.8), Vector3.new(1.1, 3.6, -2), METAL)
	block(model, "Muzzle", Vector3.new(0.4, 0.4, 0.4), Vector3.new(1.1, 3.65, -3.6), TIP, Enum.Material.Neon)
	model.WorldPivot = CFrame.new()
	return model
end

-- O Humanoid religa a colisão do tronco: chamar antes de cada passo da física.
function Soldier.Ghost(model: Model)
	for _, name in { "UpperTorso", "LowerTorso", "Head", "HumanoidRootPart" } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.CanCollide = false
		end
	end
end

-- Liga e desliga as chamas do jetpack.
function Soldier.SetThrust(model: Model, on: boolean)
	for _, flame in model:GetChildren() do
		if flame.Name == "Flame" and flame:IsA("BasePart") then
			-- Chama tremida: o brilho varia a cada quadro.
			flame.Transparency = if on then 0.1 + math.random() * 0.35 else 1
			for _, child in flame:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child.Enabled = on
				end
			end
		end
	end
end

function Soldier.Build(): Model
	local template = ReplicatedStorage:FindFirstChild(Config.Rig)
	if template and template:IsA("Model") then
		return template:Clone()
	end
	return standIn()
end

local function load(animator: Animator, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Priority = priority
	track.Looped = true
	return track
end

-- Chamar com o soldado já no Workspace. Devolve a função que liga e desliga a corrida.
function Soldier.Animate(model: Model): (running: boolean) -> ()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return function(_running: boolean) end
	end
	local idle = load(animator, Config.IdleAnimation, Enum.AnimationPriority.Idle)
	local run = load(animator, Config.RunAnimation, Enum.AnimationPriority.Movement)
	-- Braço direito estendido segurando o rifle, por cima das outras.
	local hold = load(animator, Config.HoldAnimation, Enum.AnimationPriority.Action)
	if idle then
		idle:Play()
	end
	if hold then
		hold:Play()
	end
	local current = false
	return function(running: boolean)
		if not run or running == current then
			return
		end
		current = running
		if running then
			run:Play(FADE_SECONDS, 1, Config.RunAnimationSpeed)
		else
			run:Stop(FADE_SECONDS)
		end
	end
end

return Soldier
