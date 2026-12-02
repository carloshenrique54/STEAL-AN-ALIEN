--!strict
-- Comandos de chat para testes. Ativos só no Studio ou para Config.Debug.AdminUserIds.
--   /gosma <quantia>   adiciona (ou remove, se negativa) Gosma
--   /dados             mostra um resumo do perfil no Output
--   /alien <Especie> [Mutacao]  cria um alien e coloca na primeira câmara livre
--   /coletar           recolhe a Gosma das câmaras (igual ao Painel de Coleta)
--   /tempo <segundos>  adianta a produção das câmaras (testar acúmulo e teto)
--   /resetdados        apaga o progresso e desconecta

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local DebugConfig = require(ReplicatedStorage.Shared.Config.Debug)
local AlienService = require(script.Parent.AlienService)
local ChamberService = require(script.Parent.ChamberService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)

type Command = {
	Alias: string,
	Run: (player: Player, args: { string }) -> string,
}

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
			print(`[Debug] {player.Name} {command.Alias}: {command.Run(player, args)}`)
		end)
		textCommand.Parent = TextChatService
	end
end

return DebugService
