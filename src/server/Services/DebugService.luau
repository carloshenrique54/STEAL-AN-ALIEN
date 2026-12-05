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
--   /novato <fim|inicio> encerra ou recomeça a proteção de novato
--   /nivel <1-3>       muda o nível da base e a reconstrói (lasers no 3)
--   /amigo <jogador>   liga ou desliga a amizade com outro jogador do servidor
--   /roubo <jogador>   diz o que impede você de roubar cada alien dele
--   /limpardefesa      destranca a porta, zera a recarga, o escudo e o limite por vítima
--   /evento [ovnis|tempestade] [ja]  força um evento (com o aviso de 15 s; "ja" pula o aviso)
--   /evento fim        cancela o aviso ou encerra o evento; sem nada, mostra a agenda
--   /tutorial [reiniciar|pular|mutacao]  mostra, recomeça ou encerra o tutorial; "mutacao"
--                      libera agora a mutação grátis do novato
--   /fora <minutos>    finge que você saiu há tantos minutos (ganhos offline)
--   /mercador [colecionador|cosmico|fim]  chama um mercador especial ou manda embora
--   /somcaptura <1-5>  escolhe (nesta sessão) a música da captura e toca
--   /resetdados        apaga o progresso e desconecta
-- As respostas vão para o Output (servidor) e para o chat do jogador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local CaptureMusic = require(ReplicatedStorage.Shared.Config.CaptureMusic)
local DebugConfig = require(ReplicatedStorage.Shared.Config.Debug)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local ChamberService = require(script.Parent.ChamberService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local FriendService = require(script.Parent.FriendService)
local HuntService = require(script.Parent.HuntService)
local MerchantService = require(script.Parent.MerchantService)
local MutationService = require(script.Parent.MutationService)
local OfflineService = require(script.Parent.OfflineService)
local SecurityService = require(script.Parent.SecurityService)
local StealService = require(script.Parent.StealService)
local TutorialService = require(script.Parent.TutorialService)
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

-- Outro jogador do servidor pelo começo do nome (ou do nome de exibição).
local function findOther(player: Player, name: string?): Player?
	if not name or name == "" then
		return nil
	end
	local wanted = string.lower(name)
	for _, other in Players:GetPlayers() do
		if
			other ~= player
			and (
				string.sub(string.lower(other.Name), 1, #wanted) == wanted
				or string.sub(string.lower(other.DisplayName), 1, #wanted) == wanted
			)
		then
			return other
		end
	end
	return nil
end

local commands: { Command } = {
	{
		Alias = "/novato",
		Run = function(player, args)
			if args[1] ~= "fim" and args[1] ~= "inicio" then
				return "uso: /novato <fim|inicio>"
			end
			DataService:SetPlaytime(player, if args[1] == "fim" then Economy.NoviceProtectionSeconds else 0)
			return if args[1] == "fim"
				then "proteção de novato encerrada"
				else "proteção de novato recomeçada"
		end,
	},
	{
		Alias = "/nivel",
		Run = function(player, args)
			local level = tonumber(args[1])
			local data = DataService:GetData(player)
			local config = if level then BaseLevels.List[level] else nil
			if not data or not config or not config.InMVP then
				return "uso: /nivel <1-3>"
			end
			if AlienService:IsCarrying(player) then
				return "entregue o alien antes"
			end
			for slot in data.Chambers do
				if (tonumber(slot) or 0) > config.Chambers then
					return "há aliens em câmaras que o nível menor não tem (venda antes)"
				end
			end
			data.BaseLevel = config.Level
			player:SetAttribute("BaseLevel", data.BaseLevel)
			BaseService:Rebuild(player)
			return `base nível {config.Level} ({config.Name})`
		end,
	},
	{
		Alias = "/amigo",
		Run = function(player, args)
			local other = findOther(player, args[1])
			if not other then
				return "uso: /amigo <jogador>"
			end
			local friends = not FriendService:AreFriends(player, other)
			FriendService:SetFriends(player, other, friends)
			return `{other.Name} agora {if friends then "é" else "não é"} seu amigo`
		end,
	},
	{
		Alias = "/roubo",
		Run = function(player, args)
			local other = findOther(player, args[1])
			if not other then
				return "uso: /roubo <jogador>"
			end
			return StealService:Explain(player, other)
		end,
	},
	{
		Alias = "/limpardefesa",
		Run = function(player)
			local data = DataService:GetData(player)
			if not data then
				return "perfil não carregado"
			end
			table.clear(data.RobbedBy)
			SecurityService:Reset(player)
			return "porta destrancada; recarga, escudo e limite por vítima zerados"
		end,
	},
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
				if spot.Occupied and spot.Owner == nil and ZoneService:CanHunt(player, spot.Zone) then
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
				return candidate.Occupied
					and candidate.Owner == nil
					and ZoneService:CanHunt(player, candidate.Zone)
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
		Alias = "/evento",
		Run = function(_, args)
			if not args[1] then
				return EventService:Describe()
			end
			if args[1] == "fim" then
				return if EventService:Stop() then "evento encerrado" else "nenhum evento para encerrar"
			end
			for _, event in Events.List do
				if event.Command == args[1] then
					local warning = if args[2] == "ja" then 0 else Events.WarningSeconds
					return if EventService:Force(event.Id, warning)
						then EventService:Describe()
						else "já há um evento (use /evento fim)"
				end
			end
			return "uso: /evento [ovnis|tempestade] [ja] | /evento fim"
		end,
	},
	{
		Alias = "/mercador",
		Run = function(_, args)
			if args[1] == "fim" then
				return if MerchantService:Force(nil) then "mercador foi embora" else "não há especial"
			end
			local ids: { [string]: string } = { colecionador = "Colecionador", cosmico = "Cosmico" }
			local id = ids[args[1] or ""]
			if not id then
				return "uso: /mercador [colecionador|cosmico|fim]"
			end
			return if MerchantService:Force(id) then `{id} chegou` else "já há um especial (/mercador fim)"
		end,
	},
	{
		Alias = "/somcaptura",
		Run = function(player, args)
			local index = tonumber(args[1])
			local option = if index then CaptureMusic.Options[index] else nil
			if not option then
				return `uso: /somcaptura <1-{#CaptureMusic.Options}>`
			end
			player:SetAttribute("CaptureMusic", index)
			player:SetAttribute("CaptureMusicAt", os.clock())
			return `captura: {index} - {option.Name}`
		end,
	},
	{
		Alias = "/tutorial",
		Run = function(player, args)
			local data = DataService:GetData(player)
			if not data then
				return "perfil não carregado"
			end
			if args[1] == "reiniciar" then
				TutorialService:SetStep(player, "Hunt")
				data.Tutorial.MutationUsed = false
				DataService:SetPlaytime(player, 0)
			elseif args[1] == "pular" then
				TutorialService:SetStep(player, "Done")
			elseif args[1] == "mutacao" then
				data.Tutorial.MutationUsed = false
				DataService:SetPlaytime(
					player,
					math.max(DataService:GetPlaytime(player), Tutorial.MutationUnlockSeconds)
				)
			elseif args[1] then
				return "uso: /tutorial [reiniciar|pular|mutacao]"
			end
			local state, left = MutationService:GetState(player)
			return `passo {data.Tutorial.Step} | mutação {state} ({math.ceil(left)} s)`
		end,
	},
	{
		Alias = "/fora",
		Run = function(player, args)
			local minutes = tonumber(args[1])
			if not minutes or minutes ~= minutes or minutes <= 0 or minutes == math.huge then
				return "uso: /fora <minutos>"
			end
			OfflineService:Simulate(player, math.floor(minutes * 60))
			return `voltou depois de {minutes} min, saldo {CurrencyService:Get(player)}`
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
