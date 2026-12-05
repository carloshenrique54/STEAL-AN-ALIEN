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

local function buildLabel(speciesId: string, mutationId: string?, gps: number, diameter: number): BillboardGui
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local mutationName = if mutationId then Mutations.ById[mutationId].DisplayName else nil

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, 80)
	gui.StudsOffset = Vector3.new(0, diameter / 2 + 2, 0)
	-- Aparece através do vidro da câmara e das outras câmaras da frente.
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(rarity.Color)
	label.TextStrokeTransparency = 0
	label.Text = `{species.DisplayName}{if mutationName then ` ({mutationName})` else ""}\n`
		.. `{Format.Number(gps)}/s · {rarity.DisplayName}`
	label.Parent = gui
	return gui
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
