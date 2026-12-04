--!strict
-- Ciclo de vida dos perfis salvos (ProfileStore com trava de sessão).
-- Outros serviços nunca guardam a tabela de dados: sempre chamam GetData.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local Migrations = require(script.Migrations)
local Template = require(script.Template)

type PlayerData = Types.PlayerData
type Profile = ProfileStore.Profile<PlayerData>

local STORE_NAME = "PlayerData"
local KEY_PREFIX = "Player_"

local store = ProfileStore.New(STORE_NAME, Template.Create() :: any)

local profiles: { [Player]: Profile } = {}
local playtimeClock: { [Player]: number } = {}

local DataService = {
	-- Disparado quando o perfil está pronto para uso.
	ProfileLoaded = Signal.new() :: Signal.Signal<Player, PlayerData>,
}

function DataService:GetData(player: Player): PlayerData?
	local profile = profiles[player]
	if profile and profile:IsActive() then
		return profile.Data
	end
	return nil
end

function DataService:IsLoaded(player: Player): boolean
	return DataService:GetData(player) ~= nil
end

-- Tempo total de jogo, incluindo a sessão atual.
function DataService:GetPlaytime(player: Player): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	return data.PlaytimeSeconds + (os.clock() - (playtimeClock[player] or os.clock()))
end

-- Pede a gravação do perfil já (ex.: logo depois de um roubo mudar a posse de um alien).
function DataService:Save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Define o tempo total de jogo (uso exclusivo de debug: testar a proteção de novato).
function DataService:SetPlaytime(player: Player, seconds: number)
	local data = DataService:GetData(player)
	if data then
		data.PlaytimeSeconds = seconds
		playtimeClock[player] = os.clock()
	end
end

-- Apaga o progresso do jogador (uso exclusivo de debug) e o desconecta.
function DataService:ResetData(player: Player)
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return
	end
	profile.Data = Template.Create() :: any
	player:Kick("Dados resetados. Entre novamente.")
end

local function foldPlaytime(player: Player, data: PlayerData)
	local now = os.clock()
	data.PlaytimeSeconds += now - (playtimeClock[player] or now)
	playtimeClock[player] = now
	data.LastSeen = os.time()
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(
		KEY_PREFIX .. player.UserId,
		{
			Cancel = function()
				return player.Parent ~= Players
			end,
		} :: any
	)

	if profile == nil then
		if player.Parent == Players then
			player:Kick("Não foi possível carregar seus dados. Tente entrar novamente.")
		end
		return
	end

	if not Migrations.Run(profile.Data) then
		profile:EndSession()
		player:Kick("Este servidor está desatualizado. Entre em outro servidor.")
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	profile.OnSave:Connect(function()
		foldPlaytime(player, profile.Data)
	end)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		playtimeClock[player] = nil
		if player.Parent == Players then
			player:Kick("Sua sessão foi aberta em outro servidor. Entre novamente.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	playtimeClock[player] = os.clock()
	DataService.ProfileLoaded:Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession()
	end
end

-- Sem acesso ao DataStore (Studio sem "Enable Studio Access to API Services" ou lugar não
-- publicado) o ProfileStore cai num armazenamento de mentira que só vive enquanto o servidor
-- roda: o progresso some ao parar o teste. Avisa para não parecer bug de salvamento.
local function warnIfNoDataStore()
	local ok, err = pcall(function()
		DataStoreService:GetDataStore("Probe"):GetAsync("probe")
	end)
	if ok then
		print("[Data] DataStore disponível: o progresso é salvo de verdade.")
	else
		warn(`[Data] DataStore INDISPONÍVEL ({err}): o progresso NÃO persiste entre testes.`)
	end
end

function DataService:Start()
	task.spawn(warnIfNoDataStore)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
