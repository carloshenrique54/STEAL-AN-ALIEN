--!strict
-- Comandos de chat para testes. Ativos só no Studio ou para Config.Debug.AdminUserIds.
--   /gosma <quantia>   adiciona (ou remove, se negativa) Gosma
--   /dados             mostra um resumo do perfil no Output
--   /resetdados        apaga o progresso e desconecta

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local DebugConfig = require(ReplicatedStorage.Shared.Config.Debug)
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
