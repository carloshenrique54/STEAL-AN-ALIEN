--!strict
-- Esconderijos da caçada (GDD seção 9). Mantém até Hunt.MaxSpots esconderijos nas zonas
-- ativas; de tempos em tempos um deles solta um alien (até Hunt.MaxOutside fora ao mesmo
-- tempo), com raridade e espécie sorteadas AQUI no servidor, e depois ele volta a se esconder.
-- Hierarquia: Workspace.HidingSpots > Spot<N> (Model, atributos SpotId, Zone, State)
--   Rock (Part)   e, quando State = "Out", o alien (Part "Alien", atributos Species e Rarity).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Hunt = require(ReplicatedStorage.Shared.Config.Hunt)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Production = require(ReplicatedStorage.Shared.Logic.Production)
local RarityRoll = require(ReplicatedStorage.Shared.Logic.RarityRoll)
local SpotPlacement = require(ReplicatedStorage.Shared.Logic.SpotPlacement)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)

export type Spot = {
	Id: number,
	Zone: string,
	Position: Vector3,
	Model: Model,
	State: "Hidden" | "Out",
	Alien: Part?,
	-- Caçador que arpoou o alien: ninguém mais pode arpoá-lo enquanto durar o puxão.
	ClaimedBy: Player?,
	-- os.clock() em que o alien volta a se esconder
	ExpiresAt: number,
}

local ROCK_SIZE = Vector3.new(7, 4, 7)
local ROCK_COLOR = Color3.fromRGB(176, 120, 84)
local EMERGE_DISTANCE = 6

local spots: { [number]: Spot } = {}
local spotCount = 0
local outsideCount = 0
local nextSpotId = 1
local folder: Folder

-- Espécies por raridade, para o sorteio da espécie depois da raridade.
local speciesByRarity: { [string]: { string } } = {}
for _, species in Species.List do
	local bucket = speciesByRarity[species.Rarity] or {}
	table.insert(bucket, species.Id)
	speciesByRarity[species.Rarity] = bucket
end

local HuntService = {}

local function activeZones(): { Zones.Zone }
	local active = {}
	for _, zone in Zones.List do
		if zone.Active then
			table.insert(active, zone)
		end
	end
	return active
end

-- Espécie da raridade sorteada; se não houver nenhuma, desce para a raridade abaixo.
local function pickSpecies(rarityId: string): string
	local order = Rarities.ById[rarityId].Order
	for lower = order, 1, -1 do
		local bucket = speciesByRarity[Rarities.List[lower].Id]
		if bucket and #bucket > 0 then
			return bucket[math.random(#bucket)]
		end
	end
	error("nenhuma espécie configurada")
end

local function createSpot(zone: Zones.Zone): Spot?
	local points: { SpotPlacement.Point } = {}
	for _, spot in spots do
		table.insert(points, { X = spot.Position.X, Z = spot.Position.Z })
	end

	local point: SpotPlacement.Point? = nil
	for _ = 1, Hunt.PlacementAttempts do
		local candidate = SpotPlacement.RandomPointInAnnulus(
			zone.InnerRadius,
			zone.OuterRadius,
			math.random(),
			math.random()
		)
		if SpotPlacement.IsFarEnough(points, candidate, Hunt.MinSpotSpacing) then
			point = candidate
			break
		end
	end
	if not point then
		return nil
	end

	local id = nextSpotId
	nextSpotId += 1
	local position = Vector3.new(point.X, Plots.GroundY + ROCK_SIZE.Y / 2, point.Z)

	local model = Instance.new("Model")
	model.Name = `Spot{id}`
	model:SetAttribute("SpotId", id)
	model:SetAttribute("Zone", zone.Id)
	model:SetAttribute("State", "Hidden")

	local rock = Instance.new("Part")
	rock.Name = "Rock"
	rock.Anchored = true
	rock.Size = ROCK_SIZE
	rock.CFrame = CFrame.new(position) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	rock.Color = ROCK_COLOR
	rock.Material = Enum.Material.Slate
	rock.TopSurface = Enum.SurfaceType.Smooth
	rock.BottomSurface = Enum.SurfaceType.Smooth
	rock.Parent = model
	model.PrimaryPart = rock
	model.Parent = folder

	local spot: Spot = {
		Id = id,
		Zone = zone.Id,
		Position = position,
		Model = model,
		State = "Hidden",
		Alien = nil,
		ClaimedBy = nil,
		ExpiresAt = 0,
	}
	spots[id] = spot
	spotCount += 1
	return spot
end

local function fillSpots()
	local zones = activeZones()
	if #zones == 0 then
		warn("[Hunt] nenhuma zona ativa em Config/Zones")
		return
	end
	local failures = 0
	while spotCount < Hunt.MaxSpots and failures < 5 do
		if not createSpot(zones[math.random(#zones)]) then
			failures += 1
		end
	end
end

-- Solta um alien: a raridade é sorteada agora, com o teto da zona do esconderijo.
-- forcedSpeciesId é só para debug (/sair <Especie>).
function HuntService:Emerge(spot: Spot, forcedSpeciesId: string?)
	if spot.State ~= "Hidden" then
		return
	end
	local speciesId: string
	if forcedSpeciesId and Species.ById[forcedSpeciesId] then
		speciesId = forcedSpeciesId
	else
		local zone = Zones.ById[spot.Zone]
		local maxOrder = Rarities.ById[zone.MaxRarity].Order
		local rarityId = RarityRoll.Roll(Rarities.List :: any, maxOrder, math.random(), nil)
		speciesId = pickSpecies(rarityId)
	end
	local species = Species.ById[speciesId]

	local alien = AlienModel.Build(speciesId, nil, Production.GosmaPerSecond(species.GosmaPerSecond, nil))
	local angle = math.random() * math.pi * 2
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * EMERGE_DISTANCE
	alien.CFrame = CFrame.new(
		Vector3.new(spot.Position.X, Plots.GroundY + AlienModel.Size / 2, spot.Position.Z) + offset
	)
	alien.Parent = spot.Model

	spot.Alien = alien
	spot.State = "Out"
	spot.ExpiresAt = os.clock() + Hunt.OutsideSeconds
	spot.Model:SetAttribute("State", "Out")
	outsideCount += 1
end

function HuntService:Hide(spot: Spot)
	if spot.State ~= "Out" then
		return
	end
	if spot.Alien then
		spot.Alien:Destroy()
		spot.Alien = nil
	end
	spot.State = "Hidden"
	spot.ClaimedBy = nil
	spot.Model:SetAttribute("State", "Hidden")
	outsideCount -= 1
end

-- Reserva o alien para um caçador. Falha se já foi arpoado por outro ou não está fora.
function HuntService:Claim(spot: Spot, player: Player): boolean
	if spot.State ~= "Out" or spot.ClaimedBy ~= nil or spots[spot.Id] ~= spot then
		return false
	end
	spot.ClaimedBy = player
	if spot.Alien then
		spot.Alien:SetAttribute("Claimed", true)
	end
	return true
end

-- Captura: remove o alien e o esconderijo; o laço de manutenção repõe outro em seguida.
function HuntService:Capture(spot: Spot)
	if spot.State ~= "Out" or spots[spot.Id] ~= spot then
		return
	end
	spots[spot.Id] = nil
	spotCount -= 1
	outsideCount -= 1
	spot.State = "Hidden"
	spot.ClaimedBy = nil
	spot.Alien = nil
	spot.Model:Destroy()
end

function HuntService:GetSpots(): { [number]: Spot }
	return spots
end

function HuntService:GetOutsideCount(): number
	return outsideCount
end

function HuntService:GetSpotCount(): number
	return spotCount
end

function HuntService:GetNearestSpot(position: Vector3, state: ("Hidden" | "Out")?): Spot?
	local best: Spot? = nil
	local bestDistance = math.huge
	for _, spot in spots do
		if state == nil or spot.State == state then
			local distance = (spot.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = spot, distance
			end
		end
	end
	return best
end

local function hideExpired(now: number)
	for _, spot in spots do
		if spot.State == "Out" and spot.ClaimedBy == nil and now >= spot.ExpiresAt then
			HuntService:Hide(spot)
		end
	end
end

local function emergeRandom()
	if outsideCount >= Hunt.MaxOutside then
		return
	end
	local hidden: { Spot } = {}
	for _, spot in spots do
		if spot.State == "Hidden" then
			table.insert(hidden, spot)
		end
	end
	if #hidden > 0 then
		HuntService:Emerge(hidden[math.random(#hidden)])
	end
end

function HuntService:Init()
	folder = Instance.new("Folder")
	folder.Name = "HidingSpots"
	folder.Parent = Workspace
end

function HuntService:Start()
	fillSpots()
	local lastEmerge = os.clock()
	while true do
		task.wait(Hunt.TickSeconds)
		local now = os.clock()
		hideExpired(now)
		fillSpots()
		if now - lastEmerge >= Hunt.AmbientEmergeIntervalSeconds then
			lastEmerge = now
			emergeRandom()
		end
	end
end

return HuntService
