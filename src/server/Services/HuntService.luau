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
-- Cápsula de evento (atributo Capsule): um alien já fora, sem rocha (Pod no lugar), que some em
-- vez de se esconder e não conta nos limites do mapa.
-- Montinho particular (atributo Owner = UserId): o esconderijo do tutorial. Só o dono usa, só sai
-- com isca, solta sempre a mesma espécie e também fica fora dos limites do mapa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Appearance = require(ReplicatedStorage.Shared.Config.Appearance)
local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local FleeConfig = require(ReplicatedStorage.Shared.Config.Flee)
local Hunt = require(ReplicatedStorage.Shared.Config.Hunt)
local Map = require(ReplicatedStorage.Shared.Config.Map)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Flee = require(ReplicatedStorage.Shared.Logic.Flee)
local MapLayout = require(ReplicatedStorage.Shared.Logic.MapLayout)
local Production = require(ReplicatedStorage.Shared.Logic.Production)
local RarityRoll = require(ReplicatedStorage.Shared.Logic.RarityRoll)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)
local SpotPlacement = require(ReplicatedStorage.Shared.Logic.SpotPlacement)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local SandPile = require(script.Parent.Parent.Map.SandPile)
local AlienModel = require(script.Parent.Parent.Aliens.AlienModel)

export type Spot = {
	Id: number,
	Zone: string,
	Position: Vector3,
	Model: Model,
	State: "Hidden" | "Out",
	-- Há um alien nesta rocha? Quem tem alien fora também conta.
	Occupied: boolean,
	-- Alien de cápsula de evento: qualquer um pode arpoar.
	Capsule: boolean,
	-- Montinho do tutorial: dono, espécie que sai e se o puxão é impossível de falhar.
	Owner: Player?,
	ForcedSpecies: string?,
	Safe: boolean,
	Alien: Part?,
	-- Mutação ganha ainda solto (Tempestade Radioativa): vai junto na captura.
	Mutation: string?,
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

-- Morros e dunas: nenhum esconderijo nasce em cima nem encostado.
local keepOuts = MapLayout.KeepOuts(Map)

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

-- Altura do chão sob uma peça de apoio plano: a mais baixa entre o meio e os lados, para num
-- declive ela entrar um pouco na areia em vez de ficar com um lado no ar.
local function restingHeight(x: number, z: number, reach: number): number
	local lowest = Ground.Height(x, z)
	for _, side in { { reach, 0 }, { -reach, 0 }, { 0, reach }, { 0, -reach } } do
		lowest = math.min(lowest, Ground.Height(x + side[1], z + side[2]))
	end
	return lowest
end

-- Esconderijo comum do mapa: entra nas cotas das zonas e nos limites.
local function isCommon(spot: Spot): boolean
	return not spot.Capsule and spot.Owner == nil
end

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

-- Dados e Model de um esconderijo novo, ainda sem peça nenhuma.
local function newSpot(zone: Zones.Zone, position: Vector3): Spot
	local id = nextSpotId
	nextSpotId += 1

	local model = Instance.new("Model")
	model.Name = `Spot{id}`
	model:SetAttribute("SpotId", id)
	model:SetAttribute("Zone", zone.Id)
	model:SetAttribute("State", "Hidden")
	model:SetAttribute("Occupied", false)

	return {
		Id = id,
		Zone = zone.Id,
		Position = position,
		Model = model,
		State = "Hidden",
		Occupied = false,
		Capsule = false,
		Owner = nil,
		ForcedSpecies = nil,
		Safe = false,
		Alien = nil,
		Mutation = nil,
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
end

local function createSpot(zone: Zones.Zone): Spot?
	local points: { SpotPlacement.Point } = {}
	for _, spot in spots do
		table.insert(points, { X = spot.Position.X, Z = spot.Position.Z })
	end

	local point: SpotPlacement.Point? = nil
	for _ = 1, Hunt.PlacementAttempts do
		local u1, u2 = math.random(), math.random()
		local angle = u2 * 2 * math.pi
		local candidate = SpotPlacement.RandomPointInAnnulus(
			Shape.Radius(zone.Inner, angle),
			Shape.Radius(zone.Outer, angle),
			u1,
			u2
		)
		if
			SpotPlacement.IsFarEnough(points, candidate, Hunt.MinSpotSpacing)
			and SpotPlacement.IsClear(keepOuts, candidate)
		then
			point = candidate
			break
		end
	end
	if not point then
		return nil
	end

	local floor = Plots.GroundY + restingHeight(point.X, point.Z, ROCK_SIZE.X / 2)
	local position = Vector3.new(point.X, floor + ROCK_SIZE.Y / 2, point.Z)
	local spot = newSpot(zone, position)

	local rock = Instance.new("Part")
	rock.Name = "Rock"
	rock.Anchored = true
	rock.Size = ROCK_SIZE
	rock.CFrame = CFrame.new(position) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	rock.Color = ROCK_COLOR
	rock.Material = Enum.Material.Slate
	rock.TopSurface = Enum.SurfaceType.Smooth
	rock.BottomSurface = Enum.SurfaceType.Smooth
	rock.Parent = spot.Model
	spot.Model.PrimaryPart = rock
	spot.Model.Parent = folder

	spots[spot.Id] = spot
	spotCount += 1
	return spot
end

local function countInZone(zoneId: string): number
	local count = 0
	for _, spot in spots do
		if spot.Zone == zoneId and isCommon(spot) then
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
			if spot.Zone == zone.Id and isCommon(spot) then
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

-- Sorteia a espécie que aparece numa zona: a raridade respeita o teto da zona e os pesos extras
-- (iscas ou eventos) por cima dos pesos base.
function HuntService:RollSpecies(zoneId: string, multipliers: { [string]: number }?): string
	local maxOrder = Rarities.ById[Zones.ById[zoneId].MaxRarity].Order
	local combined = RarityRoll.Merge(Baits.BaseMultipliers, multipliers)
	return pickSpecies(RarityRoll.Roll(Rarities.List :: any, maxOrder, math.random(), combined))
end

-- Onde o alien sai: longe da rocha, num lado sem morro nem duna e dentro do anel da zona.
local function emergePoint(spot: Spot): (number, number)
	local zone = Zones.ById[spot.Zone]
	local limits = Shape.Band(zone.Inner, zone.Outer)
	local x, z = spot.Position.X, spot.Position.Z
	for _ = 1, Hunt.EmergeAttempts do
		local angle = math.random() * math.pi * 2
		x = spot.Position.X + math.cos(angle) * Hunt.EmergeDistance
		z = spot.Position.Z + math.sin(angle) * Hunt.EmergeDistance
		local from, to = limits(math.atan2(z, x))
		local radius = math.sqrt(x * x + z * z)
		local inside = radius <= to - FleeConfig.RingMargin
			and (from <= 0 or radius >= from + FleeConfig.RingMargin)
		if inside and SpotPlacement.IsClear(keepOuts, { X = x, Z = z }) then
			break
		end
	end
	return x, z
end

-- Quanto dura a apresentação da espécie; cápsula de evento cai sem ela.
local function introSeconds(spot: Spot, speciesId: string): number
	return if spot.Capsule then 0 else Appearance[speciesId] or 0
end

-- Põe o alien fora, a partir de (x, z), e deixa o esconderijo no estado "Out".
local function releaseAlien(spot: Spot, speciesId: string, x: number, z: number, outsideSeconds: number?)
	local species = Species.ById[speciesId]
	local zone = Zones.ById[spot.Zone]
	local alien = AlienModel.Build(speciesId, nil, Production.GosmaPerSecond(species.GosmaPerSecond, nil))
	local motion: Flee.Motion = {
		Behavior = species.Behavior,
		Seed = math.random(1, 10000),
		HomeX = x,
		HomeY = Plots.GroundY + AlienModel.Size / 2,
		HomeZ = z,
		Limits = Shape.Band(zone.Inner, zone.Outer),
		Ground = Ground.Height,
		-- A fuga só começa depois da apresentação.
		EmergedAt = Workspace:GetServerTimeNow() + introSeconds(spot, speciesId),
		ClaimedAt = nil,
	}
	local px, py, pz = Flee.Position(FleeConfig, motion, motion.EmergedAt)
	alien.CFrame = CFrame.new(px, py, pz)
	alien:SetAttribute("Behavior", motion.Behavior)
	alien:SetAttribute("Seed", motion.Seed)
	alien:SetAttribute("Home", Vector3.new(motion.HomeX, motion.HomeY, motion.HomeZ))
	alien:SetAttribute("EmergedAt", motion.EmergedAt)
	alien.Parent = spot.Model

	spot.Alien = alien
	spot.Motion = motion
	spot.State = "Out"
	local seconds = outsideSeconds
		or (
			if species.Behavior == "Dorminhoco"
				then FleeConfig.Dorminhoco.OutsideSeconds
				else Hunt.OutsideSeconds
		)
	spot.ExpiresAt = os.clock() + introSeconds(spot, speciesId) + seconds
	spot.Model:SetAttribute("State", "Out")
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

	local forced = spot.ForcedSpecies or forcedSpeciesId
	local speciesId = if forced and Species.ById[forced]
		then forced
		else HuntService:RollSpecies(spot.Zone, multipliers)
	local x, z = emergePoint(spot)
	releaseAlien(spot, speciesId, x, z, if spot.Owner then Tutorial.OutsideSeconds else nil)
	if baitOwner then
		spot.ReservedFor = baitOwner
		spot.ReservedUntil = os.clock() + introSeconds(spot, speciesId) + Hunt.BaitReserveSeconds
	end
	if isCommon(spot) then
		outsideCount += 1
	end
end

-- Cápsula de evento: um alien já fora do esconderijo no ponto (x, z) da zona.
function HuntService:DropCapsule(
	zoneId: string,
	x: number,
	z: number,
	speciesId: string,
	seconds: number
): Spot
	local floor = Plots.GroundY + Ground.Height(x, z)
	local spot = newSpot(Zones.ById[zoneId], Vector3.new(x, floor, z))
	spot.Capsule = true
	spot.Occupied = true
	spot.Model:SetAttribute("Occupied", true)
	spot.Model:SetAttribute("Capsule", true)

	local pod = Instance.new("Part")
	pod.Name = "Pod"
	pod.Shape = Enum.PartType.Cylinder
	pod.Size = Vector3.new(0.5, 7, 7)
	pod.CFrame = CFrame.new(x, floor + 0.25, z) * CFrame.Angles(0, 0, math.pi / 2)
	pod.Color = Color3.fromRGB(95, 232, 255)
	pod.Material = Enum.Material.Neon
	pod.Transparency = 0.35
	pod.Anchored = true
	pod.CanCollide = false
	pod.CanQuery = false
	pod.CanTouch = false
	pod.Parent = spot.Model
	spot.Model.PrimaryPart = pod

	spots[spot.Id] = spot
	releaseAlien(spot, speciesId, x, z, seconds)
	spot.Model.Parent = folder
	return spot
end

-- Montinho particular num ponto da zona. As rochas comuns paradas em volta saem do caminho
-- (o mapa repõe em outro lugar), para o sinal do Detector não confundir.
function HuntService:CreatePrivate(
	owner: Player,
	zoneId: string,
	x: number,
	z: number,
	speciesId: string,
	safe: boolean
): Spot
	for id, other in spots do
		local away = Vector3.new(other.Position.X - x, 0, other.Position.Z - z).Magnitude
		if
			isCommon(other)
			and other.State == "Hidden"
			and other.BaitedBy == nil
			and away < Hunt.MinSpotSpacing
		then
			spots[id] = nil
			spotCount -= 1
			other.Model:Destroy()
		end
	end

	local floor = Plots.GroundY + Ground.Height(x, z)
	local position = Vector3.new(x, floor + Map.Mound.Height / 2, z)
	local spot = newSpot(Zones.ById[zoneId], position)
	spot.Owner = owner
	spot.ForcedSpecies = speciesId
	spot.Safe = safe
	spot.Occupied = true
	spot.Model:SetAttribute("Occupied", true)
	spot.Model:SetAttribute("Owner", owner.UserId)

	local mound = SandPile.Build(Vector3.new(x, floor, z), math.random(1, 10000))
	mound.Name = "Rock"
	mound.Parent = spot.Model
	spot.Model.PrimaryPart = mound
	spot.Model.Parent = folder

	spots[spot.Id] = spot
	return spot
end

-- Tira o montinho do mapa (fim do passo ou saída do dono).
function HuntService:RemovePrivate(spot: Spot)
	if spot.Owner and spots[spot.Id] == spot then
		spots[spot.Id] = nil
		spot.State = "Hidden"
		spot.ClaimedBy = nil
		spot.Alien = nil
		spot.Motion = nil
		spot.Model:Destroy()
	end
end

-- O montinho ainda existe?
function HuntService:Exists(spot: Spot): boolean
	return spots[spot.Id] == spot
end

-- Este jogador pode usar o esconderijo? Montinhos particulares são só do dono.
function HuntService:CanUse(spot: Spot, player: Player): boolean
	return spot.Owner == nil or spot.Owner == player
end

-- Quantas cápsulas há no mapa e quantas delas estão arpoadas.
function HuntService:CountCapsules(): (number, number)
	local total, claimed = 0, 0
	for _, spot in spots do
		if spot.Capsule then
			total += 1
			if spot.ClaimedBy then
				claimed += 1
			end
		end
	end
	return total, claimed
end

-- Fim do evento: somem as cápsulas que ninguém está puxando.
function HuntService:ClearCapsules()
	for _, spot in spots do
		if spot.Capsule and spot.ClaimedBy == nil then
			HuntService:Hide(spot)
		end
	end
end

-- Um alien solto ganha uma mutação: muda o visual na mesma peça e vai junto na captura.
function HuntService:MutateAlien(spot: Spot, mutationId: string)
	local alien, motion = spot.Alien, spot.Motion
	if spot.State ~= "Out" or not alien or not motion then
		return
	end
	local species = Species.ById[alien:GetAttribute("Species") :: string]
	local gps = Production.GosmaPerSecond(species.GosmaPerSecond, Mutations.ById[mutationId].Multiplier)
	spot.Mutation = mutationId
	-- O Gigante cresce para cima, não para dentro do chão.
	local rise = (AlienModel.DiameterOf(mutationId) - alien.Size.Y) / 2
	AlienModel.Mutate(alien, mutationId, gps)
	if rise ~= 0 then
		motion.HomeY += rise
		alien:SetAttribute("Home", Vector3.new(motion.HomeX, motion.HomeY, motion.HomeZ))
	end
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
		or (spot.Owner == nil and not HuntService:CanBait())
		or not HuntService:CanUse(spot, player)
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
	local baitX, baitZ = spot.Position.X + 6, spot.Position.Z
	part.Position = Vector3.new(baitX, Plots.GroundY + Ground.Height(baitX, baitZ) + 0.7, baitZ)
	part.Parent = spot.Model
	spot.BaitPart = part
	spot.Model:SetAttribute("Baited", true)
	return true
end

function HuntService:Hide(spot: Spot)
	if spot.State ~= "Out" then
		return
	end
	-- A cápsula não tem rocha para onde voltar: o alien some com ela.
	if spot.Capsule then
		spots[spot.Id] = nil
		spot.State = "Hidden"
		spot.ClaimedBy = nil
		spot.Alien = nil
		spot.Motion = nil
		spot.Model:Destroy()
		return
	end
	if spot.Alien then
		spot.Alien:Destroy()
		spot.Alien = nil
	end
	spot.Motion = nil
	spot.Mutation = nil
	spot.State = "Hidden"
	spot.ClaimedBy = nil
	spot.ReservedFor = nil
	spot.ReservedUntil = 0
	spot.Model:SetAttribute("State", "Hidden")
	if isCommon(spot) then
		outsideCount -= 1
	end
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
	if isCommon(spot) then
		spotCount -= 1
		outsideCount -= 1
	end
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
		if spot.Occupied and isCommon(spot) then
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
		if spot.State == "Hidden" and spot.Occupied and spot.BaitedBy == nil and spot.Owner == nil then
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
