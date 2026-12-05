--!strict
-- Cenário e céu do mapa (docs/MAPA.md), criados quando o servidor abre.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local MapBuilder = require(script.Parent.Parent.Map.MapBuilder)

local MapService = {}

local function applySky()
	local sky = Map.Sky
	Lighting.ClockTime = sky.ClockTime
	Lighting.Brightness = sky.Brightness
	Lighting.Ambient = Color3.fromHex(sky.Ambient)
	Lighting.OutdoorAmbient = Color3.fromHex(sky.OutdoorAmbient)

	-- Sem um Sky no Lighting a atmosfera não aparece. O Sky novo usa o céu padrão do Roblox.
	if not Lighting:FindFirstChildOfClass("Sky") then
		local box = Instance.new("Sky")
		box.Parent = Lighting
	end

	-- O Roblox só usa uma atmosfera: aproveita a que o place já tiver.
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = sky.Atmosphere.Density
	atmosphere.Offset = sky.Atmosphere.Offset
	atmosphere.Color = Color3.fromHex(sky.Atmosphere.Color)
	atmosphere.Decay = Color3.fromHex(sky.Atmosphere.Decay)
	atmosphere.Glare = sky.Atmosphere.Glare
	atmosphere.Haze = sky.Atmosphere.Haze
	atmosphere.Parent = Lighting
end

-- Quem nasce dentro do raio da nave aparece preso nela.
local function warnSpawns()
	for _, instance in Workspace:GetDescendants() do
		if instance:IsA("SpawnLocation") then
			local at = instance.Position
			if math.sqrt(at.X * at.X + at.Z * at.Z) < Map.Wreck.KeepOutRadius then
				warn(
					`[Mapa] {instance:GetFullName()} fica dentro da nave cravada: mova o ponto de nascimento.`
				)
			end
		end
	end
end

function MapService:Init() end

function MapService:Start()
	applySky()
	MapBuilder.Build().Parent = Workspace
	warnSpawns()
end

return MapService
