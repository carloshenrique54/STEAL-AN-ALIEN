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

type Aura = {
	Color: Color3,
	Edge: Color3,
	-- 1 soma luz (brilho); 0 cobre (sombra).
	Glow: number,
	Texture: string,
	Light: boolean,
	-- Ajustes para auras que estouram no gráfico alto.
	Fade: number?,
	Rate: number?,
	Brightness: number?,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local auras: { [string]: Aura } = {
	Radioativo = {
		Color = rgb(150, 255, 90),
		Edge = rgb(30, 200, 60),
		Glow = 0.7,
		Texture = SMOKE,
		Light = true,
		Fade = 0.78,
		Rate = 0.6,
		Brightness = 0.5,
	},
	Congelado = {
		Color = rgb(230, 248, 255),
		Edge = rgb(110, 190, 255),
		Glow = 0.7,
		Texture = SMOKE,
		Light = true,
	},
	Sombrio = { Color = rgb(60, 10, 95), Edge = rgb(5, 0, 12), Glow = 0, Texture = SMOKE, Light = false },
	Dourado = { Color = rgb(255, 215, 80), Edge = rgb(255, 150, 0), Glow = 1, Texture = SMOKE, Light = true },
	Glitch = { Color = rgb(0, 235, 255), Edge = rgb(255, 40, 200), Glow = 1, Texture = SPARKLE, Light = true },
	Cosmico = {
		Color = rgb(150, 80, 230),
		Edge = rgb(55, 20, 110),
		Glow = 0.6,
		Texture = SMOKE,
		Light = true,
		Fade = 0.82,
		Rate = 0.5,
		Brightness = 0.4,
	},
}

-- Halo em volta do corpo, desenhado por trás dele (ZOffset) para não tapar a carinha.
local function aura(body: Part, radius: number, spec: Aura)
	local halo = particles(body, spec.Texture, spec.Color, radius * 2.8, 14 * (spec.Rate or 1))
	halo.Name = "Aura"
	halo.Color = ColorSequence.new(spec.Color, spec.Edge)
	halo.Size = NumberSequence.new(radius * 2.3, radius * 3.3)
	halo.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, spec.Fade or (if spec.Glow > 0.5 then 0.55 else 0.12)),
		NumberSequenceKeypoint.new(1, 1),
	})
	halo.LightEmission = spec.Glow
	halo.LightInfluence = 0
	halo.ZOffset = -radius * 1.1
	halo.Lifetime = NumberRange.new(0.9, 1.4)
	halo.Speed = NumberRange.new(0.1, 0.5)
	halo.Rotation = NumberRange.new(0, 360)
	halo.RotSpeed = NumberRange.new(-45, 45)
	halo.LockedToPart = true

	local wisps = particles(body, spec.Texture, spec.Color, radius * 0.65, 9 * (spec.Rate or 1))
	wisps.Name = "AuraWisps"
	wisps.Color = ColorSequence.new(spec.Color, spec.Edge)
	wisps.LightEmission = spec.Glow
	wisps.Transparency = NumberSequence.new(spec.Fade or 0.3, 1)
	wisps.Shape = Enum.ParticleEmitterShape.Sphere
	wisps.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	wisps.Acceleration = Vector3.new(0, 2.5, 0)
	wisps.SpreadAngle = Vector2.new(180, 180)

	if spec.Light then
		local light = Instance.new("PointLight")
		light.Name = "AuraLight"
		light.Color = spec.Color
		light.Range = radius * 5
		light.Brightness = spec.Brightness or 1.4
		light.Shadows = false
		light.Parent = body
	end
end

local looks: { [string]: (body: Part, radius: number) -> () } = {
	-- Verde-limão cheio, com bolhas subindo. Sem Neon no corpo: no gráfico alto ele estourava e o
	-- alien sumia no clarão.
	Radioativo = function(body)
		body.Color = Color3.fromRGB(86, 224, 48)
		body.Material = Enum.Material.SmoothPlastic
		local bubbles = particles(body, SPARKLE, Color3.fromRGB(190, 255, 120), 0.45, 6)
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
	-- Preto-arroxeado, névoa no chão e olhos vermelhos (pintados no AlienRigBuilder).
	Sombrio = function(body, radius)
		body.Color = Color3.fromRGB(38, 16, 56)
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
	-- Roxo de céu noturno pontilhado de estrelas, uma galáxia girando no alto, cometas com rastro e
	-- planetinhas (animados no cliente). O que identifica a mutação é cor e peça, que aparecem em
	-- qualquer gráfico; as partículas são só extra e ficam fracas para não estourar no gráfico alto.
	Cosmico = function(body, radius)
		body.Color = Color3.fromRGB(78, 36, 140)
		body.Material = Enum.Material.SmoothPlastic

		local twinkles = particles(body, SPARKLE, Color3.new(1, 1, 1), 0.5, 5)
		twinkles.Name = "Twinkles"
		twinkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, radius * 0.28),
			NumberSequenceKeypoint.new(1, 0),
		})
		twinkles.LightEmission = 0.7
		twinkles.Shape = Enum.ParticleEmitterShape.Sphere
		twinkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		twinkles.Speed = NumberRange.new(0)
		twinkles.Lifetime = NumberRange.new(0.5, 1.2)
		twinkles.LockedToPart = true
		twinkles.ZOffset = radius * 1.1

		local nebula = particles(body, SMOKE, Color3.fromRGB(215, 100, 230), radius, 3)
		nebula.Name = "Nebula"
		nebula.Size = NumberSequence.new(radius * 0.6, radius * 0.9)
		nebula.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.85),
			NumberSequenceKeypoint.new(1, 1),
		})
		nebula.LightEmission = 0.5
		nebula.Shape = Enum.ParticleEmitterShape.Sphere
		nebula.Speed = NumberRange.new(0)
		nebula.RotSpeed = NumberRange.new(-60, 60)
		nebula.Rotation = NumberRange.new(0, 360)
		nebula.LockedToPart = true
		nebula.ZOffset = radius

		-- Quem leva estas peças é o MutationFxController (sem o atributo Local).
		local function orbit(size: number, reach: number, height: number, angle: number, color: Color3): Part
			local orb = bit(body, "Orbit", Vector3.one * size, CFrame.new(reach, height, 0), color)
			orb.Shape = Enum.PartType.Ball
			orb:SetAttribute("Local", nil)
			orb:SetAttribute("Angle", angle)
			orb:SetAttribute("Radius", reach)
			orb:SetAttribute("Height", height)
			return orb
		end

		local function spin(orb: Part, speed: number, tilt: Vector3)
			orb:SetAttribute("Speed", speed)
			orb:SetAttribute("Tilt", tilt)
		end

		local function trail(orb: Part, color: Color3)
			local top = Instance.new("Attachment")
			top.Position = Vector3.new(0, orb.Size.Y / 2, 0)
			top.Parent = orb
			local bottom = Instance.new("Attachment")
			bottom.Position = -top.Position
			bottom.Parent = orb
			local tail = Instance.new("Trail")
			tail.Attachment0 = top
			tail.Attachment1 = bottom
			tail.Color = ColorSequence.new(color, Color3.fromRGB(70, 40, 190))
			tail.Transparency = NumberSequence.new(0.1, 1)
			tail.WidthScale = NumberSequence.new(1, 0)
			tail.Lifetime = 0.45
			tail.LightEmission = 1
			tail.LightInfluence = 0
			tail.FaceCamera = true
			tail.Parent = orb
		end

		local function comet(angle: number, speed: number, tilt: Vector3, color: Color3)
			local orb = orbit(radius * 0.2, radius + 0.85, 0, angle, color)
			spin(orb, speed, tilt)
			trail(orb, color)
		end
		comet(0, 3.1, Vector3.new(0.45, 0, 0.25), Color3.fromRGB(120, 235, 255))
		comet(2.1, -2.6, Vector3.new(-0.5, 0, -0.3), Color3.fromRGB(255, 110, 225))
		comet(4.2, 2.2, Vector3.new(0.1, 0, -0.75), Color3.fromRGB(255, 230, 140))

		local orange = orbit(radius * 0.34, radius + 1.25, -radius * 0.25, 0.8, Color3.fromRGB(255, 150, 70))
		spin(orange, 0.9, Vector3.new(0.18, 0, 0.12))
		local green = orbit(radius * 0.24, radius + 1.1, radius * 0.45, 3.9, Color3.fromRGB(80, 230, 190))
		spin(green, -1.2, Vector3.new(-0.2, 0, 0.18))

		-- Estrelas rentes à pele, em alturas e tamanhos variados.
		local sizes = { 0.12, 0.07, 0.09, 0.06 }
		for index = 1, 18 do
			local height = radius * (-0.55 + 1.2 * (index - 1) / 17)
			local reach = math.sqrt(math.max(0.05, 1 - (height / (radius * 1.05)) ^ 2)) * radius * 1.07
			local star =
				orbit(radius * sizes[index % #sizes + 1], reach, height, index * 2.4, Color3.new(1, 1, 1))
			spin(star, 0.3, Vector3.zero)
		end

		-- Galáxia em espiral de dois braços sobre a cabeça.
		local tilt = Vector3.new(0.32, 0, 0.18)
		local height = radius * 1.45
		spin(orbit(radius * 0.22, 0, height, 0, Color3.new(1, 1, 1)), 1.4, tilt)
		for arm = 0, 1 do
			for step = 1, 7 do
				local part = step / 7
				local color = Color3.fromRGB(240, 225, 255):Lerp(Color3.fromRGB(165, 105, 245), part)
				local star = orbit(
					radius * (0.14 - part * 0.085),
					radius * (0.16 + part * 0.78),
					height,
					arm * math.pi + part * 3.6,
					color
				)
				spin(star, 1.4, tilt)
			end
		end
		CollectionService:AddTag(body, "MutationFx")
	end,
}

function MutationLooks.Apply(body: Part, mutationId: string)
	local look = looks[mutationId]
	if look then
		look(body, body.Size.Y / 2)
	end
	local spec = auras[mutationId]
	if spec then
		aura(body, body.Size.Y / 2, spec)
	end
end

return MutationLooks
