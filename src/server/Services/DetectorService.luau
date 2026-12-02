--!strict
-- Detector: replica ao jogador o alcance do nível dele (atributo DetectorRange). O cliente só
-- usa para bipar e tremer; o alcance é informação, não dá vantagem que o servidor não valide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DetectorConfig = require(ReplicatedStorage.Shared.Config.Detector)
local Detector = require(ReplicatedStorage.Shared.Logic.Detector)
local DataService = require(script.Parent.DataService)

local DetectorService = {}

function DetectorService:Init()
	DataService.ProfileLoaded:Connect(function(player, data)
		player:SetAttribute(
			"DetectorRange",
			Detector.Range(DetectorConfig.RangeByLevel, data.Upgrades.Detector)
		)
	end)
end

return DetectorService
