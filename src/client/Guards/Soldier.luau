--!strict
-- Soldado de desenho animado da zona restrita, em blocos: só enfeite do cliente (não colide, não
-- barra o Arpão e nada o atinge). O pivô fica nos pés, olhando para -Z.

local Soldier = {}

local UNIFORM = Color3.fromRGB(92, 112, 72)
local DARK = Color3.fromRGB(56, 66, 48)
local SKIN = Color3.fromRGB(236, 188, 146)
local VISOR = Color3.fromRGB(255, 59, 78)
local METAL = Color3.fromRGB(70, 76, 92)
local TIP = Color3.fromRGB(0, 229, 255)

local function block(
	model: Model,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

function Soldier.Build(): Model
	local model = Instance.new("Model")
	model.Name = "Soldier"
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end
	for _, side in { -1, 1 } do
		block(model, "Boot", Vector3.new(0.9, 0.6, 1.2), at(side * 0.6, 0.3, -0.1), DARK)
		block(model, "Leg", Vector3.new(0.8, 1.8, 0.8), at(side * 0.6, 1.5, 0), UNIFORM)
	end
	block(model, "Torso", Vector3.new(2.4, 2.2, 1.3), at(0, 3.5, 0), UNIFORM)
	block(model, "Vest", Vector3.new(2.5, 1.3, 1.45), at(0, 3.7, 0), DARK)
	block(model, "Belt", Vector3.new(2.45, 0.35, 1.4), at(0, 2.55, 0), METAL)
	block(model, "Head", Vector3.new(1.4, 1.2, 1.3), at(0, 5.2, 0), SKIN)
	block(model, "Helmet", Vector3.new(1.8, 0.8, 1.7), at(0, 5.95, 0), DARK)
	block(model, "Visor", Vector3.new(1.45, 0.35, 0.2), at(0, 5.35, -0.66), VISOR, Enum.Material.Neon)
	-- Braços estendidos segurando a arma na frente do peito.
	for _, side in { -1, 1 } do
		block(model, "Arm", Vector3.new(0.6, 0.6, 1.6), at(side * 1.15, 3.7, -0.85), UNIFORM)
	end
	block(model, "Gun", Vector3.new(0.6, 0.7, 3), at(0.35, 3.5, -2), METAL)
	block(model, "Grip", Vector3.new(0.4, 0.8, 0.5), at(0.35, 2.9, -1.3), DARK)
	block(model, "Muzzle", Vector3.new(0.45, 0.45, 0.5), at(0.35, 3.55, -3.7), TIP, Enum.Material.Neon)
	model.WorldPivot = CFrame.new()
	return model
end

return Soldier
