--!strict
-- Modelo de um alien: o corpo (a peça "Alien", um elipsoide na cor da raridade) com as peças da
-- espécie (Logic/AlienRig) presas por juntas, letreiro e o visual da mutação (MutationLooks). O
-- cliente anima (AlienAnimationController). Usado nas câmaras, na caçada e na Câmara de Mutação.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienRigBuilder = require(script.Parent.AlienRigBuilder)
local MutationLooks = require(script.Parent.MutationLooks)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local AlienRig = require(ReplicatedStorage.Shared.Logic.AlienRig)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)

-- Cores do letreiro (as da carta, UI/Plate, que é do cliente).
local PLATE = Color3.fromRGB(30, 33, 62)
local LINE = Color3.fromRGB(14, 16, 22)
local STOLEN = Color3.fromRGB(255, 90, 90)

local AlienModel = {
	Size = 3,
}

-- Diâmetro do corpo (o Gigante é maior).
function AlienModel.DiameterOf(mutationId: string?): number
	return AlienModel.Size * MutationLooks.Scale(mutationId)
end

local function bodyColor(speciesId: string): Color3
	local rig = AlienRig.Get(speciesId)
	local rarity = Rarities.ById[Species.ById[speciesId].Rarity]
	return Color3.fromHex(rig and rig.Tint or rarity.Color)
end

local function rounded(item: GuiObject, color: Color3, edge: Color3, radius: number)
	item.BackgroundColor3 = color
	item.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = item
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Edge"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = edge
	stroke.Thickness = 2.5
	stroke.Parent = item
end

local function words(parent: Instance, name: string, content: string, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = content
	label.Parent = parent
	return label
end

-- Letreiro no desenho da carta: placa azul-escura com o contorno na cor da raridade ("Plate", com
-- "Name" e "Info") e, nos mutados, a ficha da mutação em cima ("Mutation").
local function buildLabel(speciesId: string, mutationId: string?, gps: number, diameter: number): BillboardGui
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local color = Color3.fromHex(rarity.Color)
	local mutation = if mutationId then Mutations.ById[mutationId] else nil

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(168, 76)
	gui.StudsOffset = Vector3.new(0, diameter / 2 + 2, 0)
	-- Aparece através do vidro da câmara e das outras câmaras da frente.
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Position = UDim2.fromOffset(4, 24)
	plate.Size = UDim2.fromOffset(160, 48)
	rounded(plate, PLATE, color, 12)
	plate.Parent = gui
	local name = words(plate, "Name", species.DisplayName, Color3.new(1, 1, 1))
	name.Position = UDim2.fromOffset(8, 3)
	name.Size = UDim2.new(1, -16, 0, 24)
	local info = words(
		plate,
		"Info",
		`{rarity.DisplayName} · {Format.Number(gps)}/s`,
		color:Lerp(Color3.new(1, 1, 1), 0.35)
	)
	info.Position = UDim2.fromOffset(8, 28)
	info.Size = UDim2.new(1, -16, 0, 16)

	if mutation then
		local tint = Color3.fromHex(mutation.Color)
		local tag = Instance.new("Frame")
		tag.Name = "Mutation"
		tag.AnchorPoint = Vector2.new(0.5, 0)
		tag.Position = UDim2.new(0.5, 0, 0, 4)
		tag.Size = UDim2.fromOffset(112, 20)
		tag.ZIndex = 2
		rounded(tag, tint, LINE, 10)
		tag.Parent = gui
		local text = words(tag, "Text", Format.Upper(mutation.DisplayName), LINE)
		text.Position = UDim2.fromOffset(6, 2)
		text.Size = UDim2.new(1, -12, 1, -4)
		text.ZIndex = 2
	end
	return gui
end

-- Troca o letreiro pelo aviso de que o alien está sendo levado.
function AlienModel.MarkStolen(body: BasePart)
	local gui = body:FindFirstChild("Label")
	local plate = gui and gui:FindFirstChild("Plate")
	local info = plate and plate:FindFirstChild("Info")
	local edge = plate and plate:FindFirstChild("Edge")
	if info and info:IsA("TextLabel") then
		info.Text = "ROUBADO"
		info.TextColor3 = STOLEN
	end
	if edge and edge:IsA("UIStroke") then
		edge.Color = STOLEN
	end
end

-- Devolve a peça sem pai. Com mutação, passe o centro: os enfeites são montados em volta dele.
function AlienModel.Build(speciesId: string, mutationId: string?, gps: number, center: CFrame?): Part
	local species = Species.ById[speciesId]
	local part = Instance.new("Part")
	part.Name = "Alien"
	local diameter = AlienModel.DiameterOf(mutationId)
	part.Size = Vector3.one * diameter
	part.CFrame = center or CFrame.identity
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = bodyColor(speciesId)
	part:SetAttribute("Species", speciesId)
	part:SetAttribute("Rarity", species.Rarity)
	if mutationId then
		part:SetAttribute("Mutation", mutationId)
		MutationLooks.Apply(part, mutationId)
	end
	AlienRigBuilder.Attach(part, speciesId, mutationId)
	buildLabel(speciesId, mutationId, gps, diameter).Parent = part
	return part
end

-- Muda a mutação de um alien que já está no mundo, sem trocar a peça (o Arpão pode estar preso
-- nela). Quem chama cuida da posição.
function AlienModel.Mutate(part: Part, mutationId: string, gps: number)
	local speciesId = part:GetAttribute("Species") :: string
	part:ClearAllChildren()
	CollectionService:RemoveTag(part, "MutationFx")
	CollectionService:RemoveTag(part, AlienRigBuilder.Tag)
	local diameter = AlienModel.DiameterOf(mutationId)
	part.Size = Vector3.one * diameter
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 0
	part.Reflectance = 0
	part:SetAttribute("Meshed", nil)
	part:SetAttribute("Sleeper", nil)
	part.Color = bodyColor(speciesId)
	part:SetAttribute("Mutation", mutationId)
	MutationLooks.Apply(part, mutationId)
	AlienRigBuilder.Attach(part, speciesId, mutationId)
	buildLabel(speciesId, mutationId, gps, diameter).Parent = part
end

return AlienModel
