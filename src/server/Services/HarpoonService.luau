--!strict
-- Arpão e puxão (GDD seção 9). O cliente só envia intenções (disparar na direção da câmera e
-- os comandos do minigame). O servidor escolhe o alvo (mira assistida), confere alcance,
-- linha de visão e recarga, reserva o alien para quem acertou primeiro, roda o minigame do
-- comportamento do alien (Logic/Minigames) e decide o resultado.
--
-- Captura sem nenhum erro paga um bônus em Gosma (Harpoon.PerfectBonusFraction).
--
-- O alien capturado vai para a Mochila de Contenção (descarregada na base, ver BackpackService).
-- Com a mochila cheia, o disparo é recusado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FleeConfig = require(ReplicatedStorage.Shared.Config.Flee)
local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local MinigameConfig = require(ReplicatedStorage.Shared.Config.Minigames)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Aim = require(ReplicatedStorage.Shared.Logic.Aim)
local Minigames = require(ReplicatedStorage.Shared.Logic.Minigames)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local AlienService = require(script.Parent.AlienService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local HuntService = require(script.Parent.HuntService)
local ZoneService = require(script.Parent.ZoneService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local PROGRESS_INTERVAL = 0.1

type ActivePull = {
	Spot: HuntService.Spot,
	Game: Minigames.Game,
	SpeciesId: string,
	-- Relógio do jogo (Workspace:GetServerTimeNow), o mesmo que o cliente enxerga.
	LastSentAt: number,
	LastRevision: number,
}

local active: { [Player]: ActivePull } = {}
local cooldownUntil: { [Player]: number } = {}

local HarpoonService = {
	-- Um alien foi capturado: (caçador, espécie). Já está na mochila.
	Captured = Signal.new() :: Signal.Signal<Player, string>,
}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return root
end

-- Personagens, os próprios esconderijos e as ondulações do chão não bloqueiam o disparo;
-- paredes, muros de zona, morros e bases bloqueiam.
local function buildRayParams(): RaycastParams
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local spotsFolder = Workspace:FindFirstChild("HidingSpots")
	if spotsFolder then
		table.insert(ignore, spotsFolder)
	end
	local scenery = Workspace:FindFirstChild("Scenery")
	local relief = scenery and scenery:FindFirstChild("Relief")
	if relief then
		table.insert(ignore, relief)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return params
end

-- O momento da caçada, para cada tela pôr a pose no caçador e os efeitos no ponto `aim`.
local function showAct(player: Player, act: string, aim: Vector3)
	player:SetAttribute("HuntAim", aim)
	player:SetAttribute("HuntAct", act)
	-- Por último: é a mudança dele que os clientes escutam.
	player:SetAttribute("HuntActAt", Workspace:GetServerTimeNow())
end

local function miss(player: Player, now: number)
	cooldownUntil[player] = now + Harpoon.MissCooldownSeconds
	NetServer.Send(player, "HarpoonResult", false)
end

local function startPull(player: Player, data: any, spot: HuntService.Spot)
	local alien = spot.Alien :: Part
	local speciesId = alien:GetAttribute("Species") :: string
	local species = Species.ById[speciesId]
	local tier = Harpoon.Pull[species.Rarity]
	local level = math.clamp(data.Upgrades.Harpoon, 1, #Harpoon.PowerByLevel)
	local now = Workspace:GetServerTimeNow()
	local game = Minigames.new(MinigameConfig, species.Behavior, {
		Seconds = if spot.Safe then Tutorial.FirstPullSeconds else tier.Seconds,
		Jerks = if spot.Safe then 0 else tier.Jerks,
		Safe = spot.Safe,
		Power = Harpoon.PowerByLevel[level],
		JerkSeconds = Harpoon.JerkSeconds,
		GraceSeconds = Harpoon.GraceSeconds,
		IdleTimeoutSeconds = Harpoon.IdleTimeoutSeconds,
		MaxSeconds = Harpoon.MaxPullSeconds,
		Random = function()
			return math.random()
		end,
	}, now + MinigameConfig.PrepSeconds)

	active[player] = {
		Spot = spot,
		Game = game,
		SpeciesId = speciesId,
		LastSentAt = now,
		LastRevision = game:GetRevision(),
	}
	showAct(player, "Pull", HuntService:GetAlienPosition(spot) or alien.Position)
	NetServer.Send(player, "HarpoonResult", true)
	NetServer.Send(player, "PullStarted", alien, species.Behavior, game.Setup, game:GetState())
end

local function onFire(player: Player, ...: any)
	local direction = (...) :: Vector3
	local now = os.clock()
	if active[player] or now < (cooldownUntil[player] or 0) then
		return
	end
	local data = DataService:GetData(player)
	local root = getRoot(player)
	if not data or not root then
		return
	end
	-- Quem carrega um alien roubado fica sem ferramentas; atordoado, também.
	if
		AlienService:IsCarrying(player)
		or Steal.IsStunned(player:GetAttribute("StunnedUntil"), Workspace:GetServerTimeNow())
	then
		return
	end
	if AlienService:IsBackpackFull(player) then
		miss(player, now)
		NetServer.Send(player, "Notice", "Mochila cheia! Volte à base e descarregue no painel laranja.")
		return
	end

	local origin = root.Position + Vector3.new(0, Harpoon.EyeHeight, 0)
	local params = buildRayParams()
	local candidates: { Aim.Candidate } = {}
	for id, spot in HuntService:GetSpots() do
		local position = HuntService:GetAlienPosition(spot)
		if
			position
			and spot.ClaimedBy == nil
			and HuntService:CanUse(spot, player)
			and not HuntService:IsReservedForOther(spot, player, now)
			-- Alien de zona cercada só pode ser arpoado por quem tem a credencial; o de cápsula
			-- de evento, por qualquer um.
			and (spot.Capsule or ZoneService:CanHunt(player, spot.Zone))
		then
			local offset = position - origin
			if offset.Magnitude <= Harpoon.Range and Workspace:Raycast(origin, offset, params) == nil then
				table.insert(candidates, { Id = id, X = position.X, Y = position.Y, Z = position.Z })
			end
		end
	end

	local targetId = Aim.PickTarget(
		{ X = origin.X, Y = origin.Y, Z = origin.Z },
		{ X = direction.X, Y = direction.Y, Z = direction.Z },
		candidates,
		Harpoon.Range,
		math.rad(Harpoon.ConeHalfAngleDegrees)
	)
	local spot = if targetId then HuntService:GetSpots()[targetId] else nil
	-- Claim é atômico: se outro caçador arpoou no mesmo instante, este falha.
	if not spot or not HuntService:Claim(spot, player) then
		-- Onde o tiro errado acaba (só visual).
		local reach = direction * Harpoon.Range
		local blocked = Workspace:Raycast(origin, reach, params)
		showAct(player, "Shot", if blocked then blocked.Position else origin + reach)
		miss(player, now)
		return
	end
	startPull(player, data, spot)
end

local function onInput(player: Player, ...: any)
	local code = (...) :: number
	local entry = active[player]
	if entry then
		-- Metade do ping medido pelo próprio servidor: o quanto o toque demorou a chegar.
		entry.Game:Input(code, Workspace:GetServerTimeNow(), player:GetNetworkPing() / 2)
	end
end

local function finish(player: Player, result: string)
	local entry = active[player]
	if not entry then
		return
	end
	active[player] = nil
	-- Lido antes de o alien sumir ou voltar ao esconderijo.
	local alien = entry.Spot.Alien
	local last = HuntService:GetAlienPosition(entry.Spot)
		or (if alien then alien.Position else player:GetAttribute("HuntAim") :: Vector3)
	local perfect = result == "Captured" and entry.Game:IsPerfect()
	local bonus = 0

	if result == "Captured" then
		local species = Species.ById[entry.SpeciesId]
		local data = DataService:GetData(player)
		-- Pode ter ganhado uma mutação ainda solto, até no meio do puxão.
		local mutationId = entry.Spot.Mutation
		local mutation = if mutationId then Mutations.ById[mutationId] else nil
		local name = if mutation then `{species.DisplayName} {mutation.DisplayName}` else species.DisplayName
		local text = `Capturou {name} ({species.Rarity})!`
		if data then
			local id = AlienService:Give(player, entry.SpeciesId, mutationId)
			data.Stats.Captures += 1
			if id and AlienService:AddToBackpack(player, id) then
				text ..= ` Mochila {#data.Backpack}/{AlienService:GetBackpackCapacity(player)}.`
			else
				text ..= " Ficou na reserva (mochila indisponível)."
			end
			local record = if id then AlienService:GetAlien(player, id) else nil
			if perfect and record then
				bonus = math.floor(AlienService:GetSellValue(record) * Harpoon.PerfectBonusFraction)
				if bonus > 0 then
					CurrencyService:Add(player, bonus)
					text ..= ` Perfeita! +{Format.Number(bonus)} Gosma.`
				end
			end
		end
		HuntService:Capture(entry.Spot)
		NetServer.Send(player, "Notice", text)
		HarpoonService.Captured:Fire(player, entry.SpeciesId)
	else
		HuntService:Hide(entry.Spot)
		local cooldown = Harpoon.MissCooldownSeconds
		local text = if result == "Broken" then "O cabo arrebentou! O alien fugiu." else "O alien escapou!"
		local species = Species.ById[entry.SpeciesId]
		if species.Behavior == "Dorminhoco" and entry.Game:GetState().Noise >= 1 then
			text = "Muito barulho! O alien acordou e fugiu."
		end
		-- Brutamontes: quem não solta no tranco vai ao chão.
		if result == "Broken" and species.Behavior == "Brutamontes" then
			local seconds = FleeConfig.Brutamontes.KnockdownSeconds
			cooldown = math.max(cooldown, seconds)
			text = `{species.DisplayName} te derrubou!`
			NetServer.Send(player, "KnockedDown", seconds)
		end
		cooldownUntil[player] = os.clock() + cooldown
		NetServer.Send(player, "Notice", text)
	end
	showAct(
		player,
		if result ~= "Captured" then "Escaped" elseif perfect then "Perfect" else "Captured",
		last
	)
	NetServer.Send(player, "PullEnded", result, perfect, bonus)
end

local function step()
	local now = Workspace:GetServerTimeNow()
	for player, entry in active do
		local root = getRoot(player)
		local alien = entry.Spot.Alien
		local position = HuntService:GetAlienPosition(entry.Spot)
		if not root or not alien or alien.Parent == nil or not position then
			finish(player, "Escaped")
			continue
		end
		if (position - root.Position).Magnitude > Harpoon.Range * Harpoon.TetherFactor then
			finish(player, "Escaped")
			continue
		end

		local status = entry.Game:Update(now)
		if status ~= "Pulling" then
			finish(player, status)
			continue
		end

		local revision = entry.Game:GetRevision()
		if revision ~= entry.LastRevision or now - entry.LastSentAt >= PROGRESS_INTERVAL then
			entry.LastRevision = revision
			entry.LastSentAt = now
			NetServer.Send(player, "PullProgress", entry.Game:GetProgress(), entry.Game:GetState())
		end
	end
end

function HarpoonService:IsPulling(player: Player): boolean
	return active[player] ~= nil
end

function HarpoonService:Start()
	NetServer.On("HarpoonFire", onFire)
	NetServer.On("PullInput", onInput)
	RunService.Heartbeat:Connect(step)

	Players.PlayerRemoving:Connect(function(player)
		local entry = active[player]
		active[player] = nil
		cooldownUntil[player] = nil
		if entry then
			HuntService:Hide(entry.Spot)
		end
	end)
end

return HarpoonService
