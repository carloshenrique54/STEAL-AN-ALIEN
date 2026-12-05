--!strict
-- Um modelo parado de cada espécie em ReplicatedStorage.Portraits, para o cliente desenhar as
-- figuras das telas (client/UI/Portrait). Sem letreiro e sem a marca de animação do mundo.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienMeshTemplates = require(script.Parent.Parent.Aliens.AlienMeshTemplates)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)
local AlienRigBuilder = require(script.Parent.Parent.Aliens.AlienRigBuilder)
local Species = require(ReplicatedStorage.Shared.Config.Species)

local PortraitService = {}

local function build(folder: Folder, speciesId: string)
	local old = folder:FindFirstChild(speciesId)
	if old then
		old:Destroy()
	end
	local body = AlienModel.Build(speciesId, nil, Species.ById[speciesId].GosmaPerSecond)
	local label = body:FindFirstChild("Label")
	if label then
		label:Destroy()
	end
	body.Name = speciesId
	CollectionService:RemoveTag(body, AlienRigBuilder.Tag)
	body.Parent = folder
end

function PortraitService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "Portraits"
	for _, species in Species.List do
		build(folder, species.Id)
	end
	folder.Parent = ReplicatedStorage
	-- Malha que chega depois: a figura é refeita com ela.
	AlienMeshTemplates.OnReady(function(speciesId: string)
		if Species.ById[speciesId] then
			build(folder, speciesId)
		end
	end)
end

return PortraitService
