--!strict
-- Comandos de chat para testes. Ativos só no Studio ou para Config.Debug.AdminUserIds.
--   /gosma <quantia>   adiciona (ou remove, se negativa) Gosma
--   /dados             mostra um resumo do perfil no Output
--   /alien <Especie> [Mutacao]  cria um alien e coloca na primeira câmara livre
--   /coletar           recolhe a Gosma das câmaras (igual ao Painel de Coleta)
--   /tempo <segundos>  adianta a produção das câmaras (testar acúmulo e teto)
--   /mochila           mostra o conteúdo da Mochila de Contenção
--   /mutacoes [n]      sorteia n mutações (padrão 100) e compara com as chances da tabela
--   /esconderijos      quantos esconderijos e aliens fora do esconderijo existem
--   /ir                teleporta para um esconderijo aleatório de zona liberada
--   /sair [Especie]    força o esconderijo escondido mais próximo (de zona liberada) a soltar
--                      um alien (com Especie, solta essa espécie: ex. /sair Glorbo)
-- As respostas vão para o Output (servidor) e para o chat do jogador.
--   /resetdados        apaga o progresso e desconecta

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local DebugConfig = require(ReplicatedStorage.Shared.Config.Debug)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local AlienService = require(script.Parent.AlienService)
local ChamberService = require(script.Parent.ChamberService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local HuntService = require(script.Parent.HuntService)
local MutationService = require(script.Parent.MutationService)
local ZoneService = require(script.Parent.ZoneService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

type Command = {
	Alias: string,
	Run: (player: Player, args: { string }) -> string,
}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local commands: { Command } = {
	{
		Alias = "/gosma",
		Run = function(player, args)
			local amount = tonumber(args[1])
			if not amount or amount ~= amount or math.abs(amount) == math.huge then
				return "uso: /gosma <quantia>"
			end
			local ok = if amount >= 0
				then CurrencyService:Add(player, amount)
				else CurrencyService:TrySpend(player, -amount)
			return if ok
				then `saldo agora {CurrencyService:Get(player)}`
				else "falhou (perfil não carregado ou saldo insuficiente)"
		end,
	},
	{
		Alias = "/dados",
		Run = function(player)
			local data = DataService:GetData(player)
			if not data then
				return "perfil não carregado"
			end
			local alienCount = 0
			for _ in data.Aliens do
				alienCount += 1
			end
			return `v{data.Version} | Gosma {data.Gosma} | aliens {alienCount} | base nível {data.BaseLevel}`
				.. ` | tempo de jogo {math.floor(DataService:GetPlaytime(player))}s`
		end,
	},
	{
		Alias = "/alien",
		Run = function(player, args)
			local speciesId, mutationId = args[1], args[2]
			if not speciesId then
				return "uso: /alien <Especie> [Mutacao]  (ex.: /alien Zorp Dourado)"
			end
			local id = AlienService:Give(player, speciesId, mutationId)
			if not id then
				return "espécie ou mutação inválida (nomes como no Config, ex.: Zorp, Cosmico)"
			end
			local slot = AlienService:FindFreeSlot(player)
			if slot and AlienService:PlaceInChamber(player, id, slot) then
				return `alien {id} ({speciesId}) na câmara {slot}`
			end
			return `alien {id} ({speciesId}) na reserva (sem câmara livre)`
		end,
	},
	{
		Alias = "/coletar",
		Run = function(player)
			local amount = ChamberService:Collect(player)
			return `coletou {math.floor(amount)} Gosma, saldo {CurrencyService:Get(player)}`
		end,
	},
	{
		Alias = "/tempo",
		Run = function(player, args)
			local seconds = tonumber(args[1])
			if not seconds or seconds ~= seconds or math.abs(seconds) == math.huge then
				return "uso: /tempo <segundos>  (adianta a produção das câmaras)"
			end
			ChamberService:Rewind(player, seconds)
			return `câmaras adiantadas em {seconds}s, pendente {math.floor(ChamberService:GetPending(player))}`
		end,
	},
	{
		Alias = "/mochila",
		Run = function(player)
			local data = DataService:GetData(player)
			if not data then
				return "perfil não carregado"
			end
			local names = {}
			for _, alienId in data.Backpack do
				local record = data.Aliens[alienId]
				table.insert(names, if record then record.Species else "?")
			end
			return `{#names}/{AlienService:GetBackpackCapacity(player)}: {table.concat(names, ", ")}`
		end,
	},
	{
		Alias = "/mutacoes",
		Run = function(_, args)
			local rolls = math.clamp(math.floor(tonumber(args[1]) or 100), 1, 100000)
			local counts: { [string]: number } = {}
			for _ = 1, rolls do
				local id = MutationService:Roll()
				counts[id] = (counts[id] or 0) + 1
			end
			local lines = {}
			for _, mutation in Mutations.List do
				local share = (counts[mutation.Id] or 0) / rolls * 100
				table.insert(
					lines,
					`{mutation.DisplayName} {string.format("%.1f", share)}% (tabela {mutation.Weight}%)`
				)
			end
			return `{rolls} sorteios: {table.concat(lines, " | ")}`
		end,
	},
	{
		Alias = "/esconderijos",
		Run = function()
			return `{HuntService:GetSpotCount()} esconderijos ({HuntService:GetOccupiedCount()} com alien), `
				.. `{HuntService:GetOutsideCount()} aliens fora`
		end,
	},
	{
		Alias = "/ir",
		Run = function(player)
			local root = getRoot(player)
			if not root then
				return "personagem não carregado"
			end
			local list = {}
			for _, spot in HuntService:GetSpots() do
				if spot.Occupied and ZoneService:CanHunt(player, spot.Zone) then
					table.insert(list, spot)
				end
			end
			if #list == 0 then
				return "nenhum esconderijo em zona liberada"
			end
			local spot = list[math.random(#list)]
			root.CFrame = CFrame.new(spot.Position + Vector3.new(0, 8, 14))
			return `teleportado ao esconderijo {spot.Id} ({spot.Zone})`
		end,
	},
	{
		Alias = "/sair",
		Run = function(player, args)
			local root = getRoot(player)
			if not root then
				return "personagem não carregado"
			end
			local spot = HuntService:GetNearestSpot(root.Position, "Hidden", function(candidate)
				return candidate.Occupied and ZoneService:CanHunt(player, candidate.Zone)
			end)
			if not spot then
				return "nenhum esconderijo escondido"
			end
			HuntService:Emerge(spot, args[1])
			local alien = spot.Alien
			return `esconderijo {spot.Id} soltou {if alien then alien:GetAttribute("Species") else "?"}`
				.. ` ({if alien then alien:GetAttribute("Rarity") else "?"})`
		end,
	},
	{
		Alias = "/resetdados",
		Run = function(player)
			DataService:ResetData(player)
			return "progresso apagado"
		end,
	},
}

local function isAllowed(player: Player): boolean
	return RunService:IsStudio() or table.find(DebugConfig.AdminUserIds, player.UserId) ~= nil
end

local DebugService = {}

function DebugService:Start()
	if not RunService:IsStudio() and #DebugConfig.AdminUserIds == 0 then
		return
	end

	for _, command in commands do
		local textCommand = Instance.new("TextChatCommand")
		textCommand.Name = "Debug" .. command.Alias
		textCommand.PrimaryAlias = command.Alias
		textCommand.Triggered:Connect(function(source: TextSource, message: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if not player or not isAllowed(player) then
				return
			end
			local args = string.split(message, " ")
			table.remove(args, 1)
			local result = command.Run(player, args)
			print(`[Debug] {player.Name} {command.Alias}: {result}`)
			NetServer.Send(player, "DebugMessage", `{command.Alias}: {result}`)
		end)
		textCommand.Parent = TextChatService
	end
end

return DebugService
