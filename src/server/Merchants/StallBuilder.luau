--!strict
-- Barraca de mercador em blocos: estrado, balcão, toldo listrado, o mercador (personagem do
-- Roblox; um boneco de blocos segura o lugar até ele chegar), um facho para ser visto de longe, a placa e o ProximityPrompt "Negociar". O pivô fica no chão e
-- a frente (-Z) olha para o centro do mapa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Merchants = require(ReplicatedStorage.Shared.Config.Merchants)
local CatalogNpc = require(script.Parent.Parent.Npc.CatalogNpc)

local Stall = {}

local WOOD = Color3.fromRGB(150, 104, 70)
local DARK = Color3.fromRGB(78, 62, 54)
local CREAM = Color3.fromRGB(245, 232, 205)
-- Altura do degrau do mercador.
local STEP_TOP = 1.6

-- Pele, roupa e chapéu de cada mercador.
local LOOKS: { [string]: { Skin: Color3, Suit: Color3, Hat: Color3, Tall: number } } = {
	Sucateiro = {
		Skin = Color3.fromRGB(224, 172, 130),
		Suit = Color3.fromRGB(214, 112, 40),
		Hat = Color3.fromRGB(255, 205, 40),
		Tall = 0.8,
	},
	Cometa = {
		Skin = Color3.fromRGB(190, 134, 100),
		Suit = Color3.fromRGB(20, 140, 170),
		Hat = Color3.fromRGB(255, 120, 190),
		Tall = 1.8,
	},
	Colecionador = {
		Skin = Color3.fromRGB(212, 220, 214),
		Suit = Color3.fromRGB(34, 46, 40),
		Hat = Color3.fromRGB(57, 229, 140),
		Tall = 2.6,
	},
	Cosmico = {
		Skin = Color3.fromRGB(150, 255, 190),
		Suit = Color3.fromRGB(92, 42, 150),
		Hat = Color3.fromRGB(255, 210, 31),
		Tall = 1.4,
	},
}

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

local function decoration(part: Part)
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
end

local function sign(part: BasePart, title: string, detail: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.MaxDistance = 420
	gui.AlwaysOnTop = false
	local function line(text: string, y: number, height: number, tint: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, y)
		label.Size = UDim2.fromScale(1, height)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = tint
		label.TextStrokeTransparency = 0
		label.Text = text
		label.Parent = gui
	end
	line(title, 0, 0.62, color)
	line(detail, 0.64, 0.36, Color3.new(1, 1, 1))
	gui.Parent = part
end

function Stall.Build(
	id: string,
	title: string,
	detail: string,
	color: Color3,
	pivot: CFrame,
	promptDistance: number
): (Model, ProximityPrompt)
	local look = LOOKS[id] or LOOKS.Sucateiro
	local model = Instance.new("Model")
	model.Name = id
	-- Visto e procurado de longe: não sai com o streaming.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local function at(x: number, y: number, z: number): CFrame
		return pivot * CFrame.new(x, y, z)
	end

	block(model, "Deck", Vector3.new(14, 0.4, 10), at(0, 0.2, 0), DARK)
	local counter = block(model, "Counter", Vector3.new(10, 3, 2), at(0, 1.9, -3), WOOD, Enum.Material.Wood)
	block(model, "Top", Vector3.new(10.6, 0.4, 2.6), at(0, 3.6, -3), CREAM)
	for _, x in { -6, 6 } do
		for _, z in { -3.6, 3.6 } do
			block(model, "Post", Vector3.new(0.7, 10, 0.7), at(x, 5.4, z), DARK)
		end
	end
	-- Toldo listrado, inclinado para a frente.
	for stripe = 0, 6 do
		local part = block(
			model,
			"Awning",
			Vector3.new(2, 0.4, 9.4),
			at(-6 + stripe * 2, 10.7, -0.2) * CFrame.Angles(math.rad(-8), 0, 0),
			if stripe % 2 == 0 then color else CREAM
		)
		decoration(part)
	end
	block(model, "Shelf", Vector3.new(11, 0.4, 1.6), at(0, 4.4, 3.8), WOOD, Enum.Material.Wood)
	for index = -2, 2 do
		local jar = block(
			model,
			"Jar",
			Vector3.new(1.1, 1.4, 1.1),
			at(index * 2.1, 5.3, 3.8),
			if index % 2 == 0 then color else look.Hat,
			Enum.Material.Neon
		)
		decoration(jar)
	end

	-- O mercador, atrás do balcão. O de blocos sai quando o personagem fica pronto.
	-- Degrau para o balcão não esconder o mercador.
	block(
		model,
		"Step",
		Vector3.new(5, STEP_TOP - 0.4, 3),
		at(0, (STEP_TOP + 0.4) / 2, 0.4),
		WOOD,
		Enum.Material.Wood
	)
	local standIn = Instance.new("Model")
	standIn.Name = "StandIn"
	standIn.Parent = model
	block(standIn, "Body", Vector3.new(2.6, 4, 1.6), at(0, 2.4, 0.4), look.Suit)
	block(standIn, "Head", Vector3.new(1.9, 1.8, 1.7), at(0, 5.3, 0.4), look.Skin)
	for _, side in { -0.45, 0.45 } do
		local eye = block(standIn, "Eye", Vector3.new(0.4, 0.4, 0.15), at(side, 5.5, -0.5), DARK)
		decoration(eye)
	end
	block(standIn, "Brim", Vector3.new(3, 0.35, 2.8), at(0, 6.35, 0.4), look.Hat)
	block(standIn, "Hat", Vector3.new(1.8, look.Tall, 1.7), at(0, 6.5 + look.Tall / 2, 0.4), look.Hat)

	-- Facho e losango no alto, na cor do mercador.
	local beam = block(model, "Beam", Vector3.new(1.2, 70, 1.2), at(0, 47, 3.6), color, Enum.Material.Neon)
	beam.Transparency = 0.55
	decoration(beam)
	local marker = block(
		model,
		"Marker",
		Vector3.new(3.2, 3.2, 3.2),
		at(0, 15, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		color,
		Enum.Material.Neon
	)
	decoration(marker)
	sign(marker, title, detail, color)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Negociar"
	prompt.ObjectText = title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	model.PrimaryPart = counter
	model.WorldPivot = pivot
	local merchant = Merchants.ById[id]
	if merchant then
		CatalogNpc.Spawn("Keeper", merchant.Look, at(0, STEP_TOP, 0.4), model, function()
			standIn:Destroy()
		end)
	end
	return model, prompt
end

return Stall
