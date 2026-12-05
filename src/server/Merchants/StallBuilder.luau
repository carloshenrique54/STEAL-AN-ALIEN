--!strict
-- A loja de cada mercador (peças de Logic/ShopLayout), o mercador (personagem do Roblox; um boneco
-- de blocos segura o lugar até ele chegar), um facho para ser visto de longe, a placa e o
-- ProximityPrompt "Negociar". A origem (atributo Origin) fica no chão e a frente (-Z) olha para o
-- centro do mapa. Peças que se mexem levam Motion, Group e Pivot; quem mexe é o cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Merchants = require(ReplicatedStorage.Shared.Config.Merchants)
local ShopLayout = require(ReplicatedStorage.Shared.Logic.ShopLayout)
local CatalogNpc = require(script.Parent.Parent.Npc.CatalogNpc)

local Stall = {}

local DARK = Color3.fromRGB(78, 62, 54)
-- Maior lado da figura de um alien dentro da redoma.
local DISPLAY_SIZE = 2.3
local BEAM_HEIGHT = 66

local MATERIALS: { [string]: Enum.Material } = {
	Plastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Wood = Enum.Material.Wood,
	Metal = Enum.Material.Metal,
	-- O vidro é plástico transparente: o material Glass esconde o que está atrás.
	Glass = Enum.Material.SmoothPlastic,
	Fabric = Enum.Material.Fabric,
}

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

local function furnish(model: Model, shop: ShopLayout.Shop, pivot: CFrame): Part
	local counter: Part? = nil
	for _, piece in shop.Pieces do
		local part = Instance.new("Part")
		part.Name = piece.Name
		part.Anchored = true
		part.CanTouch = false
		part.Shape = (Enum.PartType :: any)[piece.Shape]
		part.Size = Vector3.new(piece.Size[1], piece.Size[2], piece.Size[3])
		part.CFrame = pivot
			* CFrame.new(piece.At[1], piece.At[2], piece.At[3])
			* CFrame.Angles(math.rad(piece.Turn[1]), math.rad(piece.Turn[2]), math.rad(piece.Turn[3]))
		part.Color = Color3.fromHex(piece.Color)
		part.Material = MATERIALS[piece.Material]
		part.Transparency = piece.Alpha
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if not piece.Solid then
			decoration(part)
		end
		if piece.Motion then
			local at = piece.Pivot or piece.At
			part:SetAttribute("Motion", piece.Motion)
			part:SetAttribute("Group", piece.Group or piece.Name)
			part:SetAttribute("Pivot", Vector3.new(at[1], at[2], at[3]))
		end
		part.Parent = model
		if piece.Name == "Counter" then
			counter = part
		end
	end
	return counter :: Part
end

-- A figura de uma espécie (ReplicatedStorage.Portraits) apoiada no chão da redoma, de frente.
local function display(model: Model, speciesId: string, at: CFrame)
	task.spawn(function()
		local portraits = ReplicatedStorage:WaitForChild("Portraits", 30)
		local source = portraits and portraits:WaitForChild(speciesId, 30)
		if not source or not source:IsA("BasePart") or not model.Parent then
			return
		end
		local body = source:Clone()
		local figure = Instance.new("Model")
		figure.Name = "Display"
		body.Parent = figure
		figure.PrimaryPart = body
		body.Anchored = true
		for _, item in figure:GetDescendants() do
			if item:IsA("BasePart") then
				item.CanCollide = false
				item.CanQuery = false
				item.CanTouch = false
			end
		end
		local _, size = figure:GetBoundingBox()
		figure:ScaleTo(DISPLAY_SIZE / math.max(size.X, size.Y, size.Z))
		figure:PivotTo(at)
		local box, fitted = figure:GetBoundingBox()
		figure:PivotTo(figure:GetPivot() + Vector3.new(0, at.Y - (box.Y - fitted.Y / 2), 0))
		figure.Parent = model
	end)
end

function Stall.Build(
	id: string,
	title: string,
	detail: string,
	color: Color3,
	pivot: CFrame,
	promptDistance: number,
	-- Espécies mostradas nas redomas (Colecionador).
	species: { string }?
): (Model, ProximityPrompt)
	local look = LOOKS[id] or LOOKS.Sucateiro
	local shop = ShopLayout.Build(id)
	local model = Instance.new("Model")
	model.Name = id
	-- Visto e procurado de longe: não sai com o streaming.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute("Origin", pivot)
	local feet = pivot * CFrame.new(shop.Keeper[1], shop.Keeper[2], shop.Keeper[3])
	local function at(x: number, y: number, z: number): CFrame
		return feet * CFrame.new(x, y, z)
	end

	local counter = furnish(model, shop, pivot)
	for index, spot in shop.Displays do
		local speciesId = species and species[index]
		if speciesId then
			display(model, speciesId, pivot * CFrame.new(spot[1], spot[2], spot[3]))
		end
	end

	-- O mercador, atrás do balcão. O de blocos sai quando o personagem fica pronto.
	local standIn = Instance.new("Model")
	standIn.Name = "StandIn"
	standIn.Parent = model
	block(standIn, "Body", Vector3.new(2.6, 4, 1.6), at(0, 2, 0), look.Suit)
	block(standIn, "Head", Vector3.new(1.9, 1.8, 1.7), at(0, 4.9, 0), look.Skin)
	for _, side in { -0.45, 0.45 } do
		local eye = block(standIn, "Eye", Vector3.new(0.4, 0.4, 0.15), at(side, 5.1, -0.9), DARK)
		decoration(eye)
	end
	block(standIn, "Brim", Vector3.new(3, 0.35, 2.8), at(0, 5.95, 0), look.Hat)
	block(standIn, "Hat", Vector3.new(1.8, look.Tall, 1.7), at(0, 6.1 + look.Tall / 2, 0), look.Hat)

	-- O losango pousado no alto da torre e o facho saindo dele, na cor do mercador.
	local beacon = pivot * CFrame.new(shop.Beacon[1], shop.Beacon[2], shop.Beacon[3])
	local beam = block(
		model,
		"Beam",
		Vector3.new(1.2, BEAM_HEIGHT, 1.2),
		beacon * CFrame.new(0, BEAM_HEIGHT / 2, 0),
		color,
		Enum.Material.Neon
	)
	beam.Transparency = 0.55
	decoration(beam)
	local marker = block(
		model,
		"Marker",
		Vector3.new(3.2, 3.2, 3.2),
		beacon * CFrame.Angles(math.rad(45), 0, math.rad(45)),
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
		CatalogNpc.Spawn("Keeper", merchant.Look, feet, model, function()
			standIn:Destroy()
		end, true)
	end
	return model, prompt
end

return Stall
