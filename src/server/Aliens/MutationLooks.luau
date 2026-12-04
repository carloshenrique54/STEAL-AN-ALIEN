--!strict
-- Visual provisório de cada mutação, montado em volta da esfera do alien. O que se mexe
-- (Glitch e Cósmico) é animado no cliente pela marca MutationFx.

local CollectionService = game:GetService("CollectionService")

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local GIANT_SCALE = 2.5

local MutationLooks = {}

function MutationLooks.Scale(mutationId: string?): number
	return if mutationId == "Gigante" then GIANT_SCALE else 1
end

local function bit(body: Part, name: string, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = body.CFrame * offset
	-- Peças ancoradas não seguem o corpo: quem anima um alien solto usa isto.
	part:SetAttribute("Local", offset)
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = body
	return part
end

local function particles(
	parent: Instance,
	texture: string,
	color: Color3,
	size: number,
	rate: number
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(0.4, 1.2)
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Parent = parent
	return emitter
end

local looks: { [string]: (body: Part, radius: number) -> () } = {
	-- Verde-neon com bolhas subindo.
	Radioativo = function(body)
		body.Color = Color3.fromRGB(80, 255, 80)
		body.Material = Enum.Material.Neon
		body.Transparency = 0.2
		local bubbles = particles(body, SPARKLE, Color3.fromRGB(190, 255, 120), 0.6, 8)
		bubbles.Acceleration = Vector3.new(0, 3, 0)
	end,
	-- Azul-gelo translúcido, cristais nas costas e fumaça fria.
	Congelado = function(body, radius)
		body.Color = Color3.fromRGB(170, 225, 255)
		body.Material = Enum.Material.Ice
		body.Transparency = 0.25
		for index = -1, 1 do
			bit(
				body,
				"Crystal",
				Vector3.new(0.4, 1.3, 0.4),
				CFrame.new(index * 0.7, radius * 0.6, radius * 0.7) * CFrame.Angles(0.6, 0, -index * 0.5),
				Color3.fromRGB(220, 245, 255)
			)
		end
		local smoke = particles(body, SMOKE, Color3.fromRGB(220, 240, 255), 1.2, 4)
		smoke.Transparency = NumberSequence.new(0.5, 1)
	end,
	-- Preto-arroxeado, olhos vermelhos e névoa no chão.
	Sombrio = function(body, radius)
		body.Color = Color3.fromRGB(38, 16, 56)
		for _, side in { -1, 1 } do
			local eye = bit(
				body,
				"Eye",
				Vector3.one * 0.45,
				CFrame.new(side * radius * 0.35, radius * 0.2, -radius * 0.92),
				Color3.fromRGB(255, 40, 40)
			)
			eye.Shape = Enum.PartType.Ball
		end
		local ground = Instance.new("Attachment")
		ground.Position = Vector3.new(0, -radius, 0)
		ground.Parent = body
		local mist = particles(ground, SMOKE, Color3.fromRGB(70, 30, 110), 1.8, 6)
		mist.SpreadAngle = Vector2.new(90, 90)
		mist.EmissionDirection = Enum.NormalId.Front
		mist.Transparency = NumberSequence.new(0.4, 1)
	end,
	-- Metal dourado com brilhos.
	Dourado = function(body)
		-- Foil: o metal liso reflete o céu e, atrás do vidro, o dourado fica apagado.
		body.Color = Color3.fromRGB(255, 176, 0)
		body.Material = Enum.Material.Foil
		body.Reflectance = 0.25
		particles(body, SPARKLE, Color3.fromRGB(255, 240, 150), 0.5, 7)
	end,
	-- Cores trocando e pedaços pulando de lugar (animação no cliente).
	Glitch = function(body, radius)
		body.Material = Enum.Material.Neon
		for index = 1, 5 do
			local angle = index / 5 * 2 * math.pi
			local offset = Vector3.new(math.cos(angle), math.sin(angle * 2) * 0.6, math.sin(angle))
				* (radius + 0.5)
			local fragment =
				bit(body, "Fragment", Vector3.one * 0.55, CFrame.new(offset), Color3.fromRGB(0, 229, 255))
			fragment:SetAttribute("Offset", offset)
		end
		CollectionService:AddTag(body, "MutationFx")
	end,
	-- Corpo de galáxia com estrelas e um anel de energia girando.
	Cosmico = function(body, radius)
		body.Color = Color3.fromRGB(28, 14, 70)
		local stars = particles(body, SPARKLE, Color3.fromRGB(255, 255, 255), 0.35, 14)
		stars.Speed = NumberRange.new(0, 0.3)
		for index = 1, 14 do
			local angle = index / 14 * 2 * math.pi
			local reach = radius + 0.9
			local orb = bit(
				body,
				"Orbit",
				Vector3.one * 0.35,
				CFrame.new(math.cos(angle) * reach, 0, math.sin(angle) * reach),
				Color3.fromRGB(150, 170, 255)
			)
			orb.Shape = Enum.PartType.Ball
			orb:SetAttribute("Angle", angle)
			orb:SetAttribute("Radius", reach)
		end
		CollectionService:AddTag(body, "MutationFx")
	end,
}

function MutationLooks.Apply(body: Part, mutationId: string)
	local look = looks[mutationId]
	if look then
		look(body, body.Size.Y / 2)
	end
end

return MutationLooks
