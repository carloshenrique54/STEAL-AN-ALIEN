--!strict
-- Altura do chão no mundo: as ondulações do mapa (Logic/Relief) calculadas das Configs. Servidor
-- e cliente chegam à mesma lista; quem põe algo no chão de caça soma Ground.Height.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local Merchants = require(ReplicatedStorage.Shared.Config.Merchants)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local Relief = require(ReplicatedStorage.Shared.Logic.Relief)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)

local function outline(name: string, angle: number): number
	if name == "Cliff" then
		return Shape.Radius(Map.Horizon.Cliff.Outline :: any, angle)
	end
	return Shape.Radius(Zones.ById[name].Outer, angle)
end

local plots = {}
for index = 1, Plots.Count do
	table.insert(plots, BaseLayout.PlotPosition(index, Plots.Count, Plots.RingRadius))
end
local stalls: { { Degrees: number, Distance: number } } = table.clone(Merchants.SpecialSpots :: any)
for _, entry in Merchants.Fixed do
	table.insert(stalls, entry.Spot)
end

local Ground = {}

Ground.Outline = outline
Ground.Swells = Relief.Build(Map, outline, Relief.Blocked(Map, plots, Plots.Size, stalls))

-- Quanto o chão sobe acima de Plots.GroundY em (x, z).
function Ground.Height(x: number, z: number): number
	return Relief.HeightAt(Ground.Swells, x, z)
end

return Ground
