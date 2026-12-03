--!strict
-- Esconderijos da caçada (GDD seção 9). Mantém até Hunt.MaxSpots esconderijos nas zonas
-- ativas; de tempos em tempos um deles solta um alien (até Hunt.MaxOutside fora ao mesmo
-- tempo), com raridade e espécie sorteadas AQUI no servidor, e depois ele volta a se esconder.
-- Só parte das rochas esconde um alien (atributo Occupied, Hunt.OccupiedFraction); rocha vazia
-- não solta alien, não aceita isca e não aparece no Detector.
-- Hierarquia: Workspace.HidingSpots > Spot<N> (Model, atributos SpotId, Zone, State)
--   Rock (Part)   e, quando State = "Out", o alien (Part "Alien", atributos Species, Rarity,
--   Behavior, Home, Seed, EmergedAt e ClaimedAt).
-- O alien foge conforme o comportamento da espécie (Logic/Flee). O servidor não move a peça:
-- calcula a posição quando precisa (GetAlienPosition) e cada cliente anima a sua cópia.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local FleeConfig = require(ReplicatedStorage.Shared.Config.Flee)
local Hunt = require(ReplicatedStorage.Shared.Config.Hunt)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Flee = require(ReplicatedStorage.Shared.Logic.Flee)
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
	-- Há um alien nesta rocha? Quem tem alien fora também conta.
	Occupied: boolean,
	Alien: Part?,
	-- Movimento de fuga do alien que está fora (instantes em Workspace:GetServerTimeNow()).
	Motion: Flee.Motion?,
	-- Caçador que arpoou o alien: ninguém mais pode arpoá-lo enquanto durar o puxão.
	ClaimedBy: Player?,
	-- Isca jogada neste esconderijo: o alien sai em EmergeAt (os.clock()) com estes multiplicadores.
	BaitedBy: Player?,
	BaitMultipliers: { [string]: number }?,
	BaitPart: Part?,
	EmergeAt: number,
	-- Alien atraído por isca fica reservado ao dono da isca até ReservedUntil (os.clock()).
	ReservedFor: Player?,
	ReservedUntil: number,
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
	model:SetAttribute("Occupied", false)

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
		Occupied = false,
		Alien = nil,
		Motion = nil,
		ClaimedBy = nil,
		BaitedBy = nil,
		BaitMultipliers = nil,
		BaitPart = nil,
		EmergeAt = 0,
		ReservedFor = nil,
		ReservedUntil = 0,
		ExpiresAt = 0,
	}
	spots[id] = spot
	spotCount += 1
	return spot
end

local function countInZone(zoneId: string): number
	local count = 0
	for _, spot in spots do
		if spot.Zone == zoneId then
			count += 1
		end
	end
	return count
end

-- Mantém a fração de rochas com alien em cada zona, escolhendo ao acaso entre as vazias.
local function balanceOccupancy()
	for _, zone in activeZones() do
		local total, occupied = 0, 0
		local empty: { Spot } = {}
		for _, spot in spots do
			if spot.Zone == zone.Id then
				total += 1
				if spot.Occupied then
					occupied += 1
				else
					table.insert(empty, spot)
				end
			end
		end
		for _ = occupied + 1, SpotPlacement.OccupiedQuota(total, Hunt.OccupiedFraction) do
			local spot = table.remove(empty, math.random(#empty)) :: Spot
			spot.Occupied = true
			spot.Model:SetAttribute("Occupied", true)
		end
	end
end

-- Cada zona mantém a sua cota (Zones.Spots), para as zonas cercadas não esvaziarem o deserto.
local function fillSpots()
	local zones = activeZones()
	if #zones == 0 then
		warn("[Hunt] nenhuma zona ativa em Config/Zones")
		return
	end
	for _, zone in zones do
		local missing = zone.Spots - countInZone(zone.Id)
		local failures = 0
		while missing > 0 and spotCount < Hunt.MaxSpots and failures < 5 do
			if createSpot(zone) then
				missing -= 1
			else
				failures += 1
			end
		end
	end
	balanceOccupancy()
end

-- Remove a isca do esconderijo (visual e dados) e devolve quem a jogou.
local function consumeBait(spot: Spot): Player?
	local owner = spot.BaitedBy
	if spot.BaitPart then
		spot.BaitPart:Destroy()
		spot.BaitPart = nil
	end
	spot.BaitedBy = nil
	spot.EmergeAt = 0
	spot.Model:SetAttribute("Baited", nil)
	return owner
end

-- Solta um alien: a raridade é sorteada agora, com o teto da zona do esconderijo e os
-- multiplicadores da isca (se houver). Se veio de isca, fica reservado a quem a jogou.
-- forcedSpeciesId é só para debug (/sair <Especie>).
function HuntService:Emerge(spot: Spot, forcedSpeciesId: string?)
	if spot.State ~= "Hidden" or not spot.Occupied then
		return
	end
	local multipliers = spot.BaitMultipliers
	spot.BaitMultipliers = nil
	local baitOwner = consumeBait(spot)

	local speciesId: string
	if forcedSpeciesId and Species.ById[forcedSpeciesId] then
		speciesId = forcedSpeciesId
	else
		local zone = Zones.ById[spot.Zone]
		local maxOrder = Rarities.ById[zone.MaxRarity].Order
		local combined = RarityRoll.Merge(Baits.BaseMultipliers, multipliers)
		local rarityId = RarityRoll.Roll(Rarities.List :: any, maxOrder, math.random(), combined)
		speciesId = pickSpecies(rarityId)
	end
	local species = Species.ById[speciesId]

	local alien = AlienModel.Build(speciesId, nil, Production.GosmaPerSecond(species.GosmaPerSecond, nil))
	local angle = math.random() * math.pi * 2
	local zone = Zones.ById[spot.Zone]
	local motion: Flee.Motion = {
		Behavior = species.Behavior,
		Seed = math.random(1, 10000),
		HomeX = spot.Position.X + math.cos(angle) * EMERGE_DISTANCE,
		HomeY = Plots.GroundY + AlienModel.Size / 2,
		HomeZ = spot.Position.Z + math.sin(angle) * EMERGE_DISTANCE,
		InnerRadius = zone.InnerRadius,
		OuterRadius = zone.OuterRadius,
		EmergedAt = Workspace:GetServerTimeNow(),
		ClaimedAt = nil,
	}
	local x, y, z = Flee.Position(FleeConfig, motion, motion.EmergedAt)
	alien.CFrame = CFrame.new(x, y, z)
	alien:SetAttribute("Behavior", motion.Behavior)
	alien:SetAttribute("Seed", motion.Seed)
	alien:SetAttribute("Home", Vector3.new(motion.HomeX, motion.HomeY, motion.HomeZ))
	alien:SetAttribute("EmergedAt", motion.EmergedAt)
	alien.Parent = spot.Model

	spot.Alien = alien
	spot.Motion = motion
	spot.State = "Out"
	local now = os.clock()
	spot.ExpiresAt = now
		+ (
			if species.Behavior == "Dorminhoco"
				then FleeConfig.Dorminhoco.OutsideSeconds
				else Hunt.OutsideSeconds
		)
	if baitOwner then
		spot.ReservedFor = baitOwner
		spot.ReservedUntil = now + Hunt.BaitReserveSeconds
	end
	spot.Model:SetAttribute("State", "Out")
	outsideCount += 1
end

-- O alien está reservado a outro caçador (isca dele ainda valendo)?
function HuntService:IsReservedForOther(spot: Spot, player: Player, now: number): boolean
	return spot.ReservedFor ~= nil and spot.ReservedFor ~= player and now < spot.ReservedUntil
end

-- Há vaga para mais um alien solto (contando as iscas que ainda vão soltar um)?
function HuntService:CanBait(): boolean
	local pending = 0
	for _, spot in spots do
		if spot.BaitedBy then
			pending += 1
		end
	end
	return outsideCount + pending < Hunt.MaxOutside
end

-- Joga uma isca no esconderijo: o alien sai em alguns segundos. Falha se a rocha está vazia, já
-- tem isca, o alien está fora ou o mapa já tem aliens demais soltos.
function HuntService:Bait(
	spot: Spot,
	player: Player,
	multipliers: { [string]: number },
	delaySeconds: number,
	colorHex: string
): boolean
	if
		spot.State ~= "Hidden"
		or not spot.Occupied
		or spot.BaitedBy ~= nil
		or spots[spot.Id] ~= spot
		or not HuntService:CanBait()
	then
		return false
	end
	spot.BaitedBy = player
	spot.BaitMultipliers = multipliers
	spot.EmergeAt = os.clock() + delaySeconds

	local part = Instance.new("Part")
	part.Name = "Bait"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * 1.4
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromHex(colorHex)
	part.Position = Vector3.new(spot.Position.X + 5, Plots.GroundY + 0.7, spot.Position.Z)
	part.Parent = spot.Model
	spot.BaitPart = part
	spot.Model:SetAttribute("Baited", true)
	return true
end

function HuntService:Hide(spot: Spot)
	if spot.State ~= "Out" then
		return
	end
	if spot.Alien then
		spot.Alien:Destroy()
		spot.Alien = nil
	end
	spot.Motion = nil
	spot.State = "Hidden"
	spot.ClaimedBy = nil
	spot.ReservedFor = nil
	spot.ReservedUntil = 0
	spot.Model:SetAttribute("State", "Hidden")
	outsideCount -= 1
end

-- Reserva o alien para um caçador. Falha se já foi arpoado por outro ou não está fora.
function HuntService:Claim(spot: Spot, player: Player): boolean
	if spot.State ~= "Out" or spot.ClaimedBy ~= nil or spots[spot.Id] ~= spot then
		return false
	end
	spot.ClaimedBy = player
	local motion = spot.Motion
	if spot.Alien and motion then
		motion.ClaimedAt = Workspace:GetServerTimeNow()
		spot.Alien:SetAttribute("ClaimedAt", motion.ClaimedAt)
	end
	return true
end

-- Onde o alien está agora (a peça do servidor fica parada no ponto de saída).
function HuntService:GetAlienPosition(spot: Spot): Vector3?
	local motion = spot.Motion
	if spot.State ~= "Out" or not motion then
		return nil
	end
	local x, y, z = Flee.Position(FleeConfig, motion, Workspace:GetServerTimeNow())
	return Vector3.new(x, y, z)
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

function HuntService:GetOccupiedCount(): number
	local count = 0
	for _, spot in spots do
		if spot.Occupied then
			count += 1
		end
	end
	return count
end

function HuntService:GetOutsideCount(): number
	return outsideCount
end

function HuntService:GetSpotCount(): number
	return spotCount
end

function HuntService:GetNearestSpot(
	position: Vector3,
	state: ("Hidden" | "Out")?,
	accept: ((spot: Spot) -> boolean)?
): Spot?
	local best: Spot? = nil
	local bestDistance = math.huge
	for _, spot in spots do
		if (state == nil or spot.State == state) and (accept == nil or accept(spot)) then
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

local function emergeBaited(now: number)
	for _, spot in spots do
		if spot.State == "Hidden" and spot.BaitedBy ~= nil and now >= spot.EmergeAt then
			HuntService:Emerge(spot)
		end
	end
end

local function emergeRandom()
	if outsideCount >= Hunt.MaxOutside then
		return
	end
	local hidden: { Spot } = {}
	for _, spot in spots do
		-- Esconderijo com isca já tem hora para soltar o alien: não gasta a vaga dele.
		if spot.State == "Hidden" and spot.Occupied and spot.BaitedBy == nil then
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
		emergeBaited(now)
		fillSpots()
		if now - lastEmerge >= Hunt.AmbientEmergeIntervalSeconds then
			lastEmerge = now
			emergeRandom()
		end
	end
end

return HuntService
