--!strict
-- Baixa as malhas de Config/AlienMeshes uma vez por servidor. Até chegarem (ou se falharem), o
-- alien usa o corpo por peças.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienMeshes = require(ReplicatedStorage.Shared.Config.AlienMeshes)

local ATTEMPTS = 3

type Template = { Natural: MeshPart, Plain: MeshPart? }

local ready: { [string]: { Template } } = {}
local listeners: { (speciesId: string) -> () } = {}

local AlienMeshTemplates = {}

local function fetch(assetId: number): MeshPart?
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(`rbxassetid://{assetId}`), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
			})
		end)
		if ok then
			return result
		end
		if attempt == ATTEMPTS then
			warn(`[AlienMeshTemplates] malha {assetId} não carregou: {result}`)
		else
			task.wait(attempt * 2)
		end
	end
	return nil
end

local function load(speciesId: string, parts: { AlienMeshes.Part })
	local templates: { Template } = {}
	for index, piece in parts do
		local natural = fetch(piece.Mesh)
		local plain = if piece.Plain then fetch(piece.Plain) else nil
		if not natural or (piece.Plain and not plain) then
			return
		end
		templates[index] = { Natural = natural, Plain = plain }
	end
	ready[speciesId] = templates
	for _, listener in listeners do
		listener(speciesId)
	end
end

-- Uma cópia nova de cada peça, na ordem de Config/AlienMeshes. Mutado, a pele usa a malha clara.
function AlienMeshTemplates.Clone(speciesId: string, mutated: boolean): { MeshPart }?
	local templates = ready[speciesId]
	if not templates then
		return nil
	end
	local copies = {}
	for index, template in templates do
		local source = if mutated and template.Plain then template.Plain else template.Natural
		copies[index] = source:Clone()
	end
	return copies
end

function AlienMeshTemplates.OnReady(listener: (speciesId: string) -> ())
	table.insert(listeners, listener)
end

for speciesId, parts in AlienMeshes do
	task.spawn(load, speciesId, parts)
end

return AlienMeshTemplates
