--!strict
-- Modelo visual provisório (greybox) de um alien: esfera na cor da raridade com letreiro.
-- Usado nas câmaras e na caçada. A arte final troca só este módulo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local AlienModel = {
	Size = 3,
}

local function buildLabel(speciesId: string, mutationId: string?, gps: number): BillboardGui
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local mutationName = if mutationId then Mutations.ById[mutationId].DisplayName else nil

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, 80)
	gui.StudsOffset = Vector3.new(0, 3, 0)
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

-- Devolve a peça sem posição e sem pai; quem chama posiciona e parenteia.
function AlienModel.Build(speciesId: string, mutationId: string?, gps: number): Part
	local species = Species.ById[speciesId]
	local part = Instance.new("Part")
	part.Name = "Alien"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * AlienModel.Size
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromHex(Rarities.ById[species.Rarity].Color)
	part:SetAttribute("Species", speciesId)
	part:SetAttribute("Rarity", species.Rarity)
	if mutationId then
		part:SetAttribute("Mutation", mutationId)
	end
	buildLabel(speciesId, mutationId, gps).Parent = part
	return part
end

return AlienModel
