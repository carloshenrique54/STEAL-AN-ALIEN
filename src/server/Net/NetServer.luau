--!strict
-- Lado servidor do Net. Cria as RemoteEvents a partir de shared/Net/Definitions.
-- Remotes ToServer só chegam ao handler depois de passar nos validadores e no limite de
-- frequência por jogador. O handler nunca recebe dado cru do cliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Definitions = require(ReplicatedStorage.Shared.Net.Definitions)
local RateLimit = require(ReplicatedStorage.Shared.Logic.RateLimit)
local Validators = require(ReplicatedStorage.Shared.Net.Validators)

local DEFAULT_MAX_PER_SECOND = 10

local remotes: { [string]: RemoteEvent } = {}
local limiters: { [string]: RateLimit.Limiter } = {}

local NetServer = {}

local function ensure()
	if next(remotes) ~= nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for name in Definitions do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:Remove(player.UserId)
		end
	end)
end

function NetServer.Send(player: Player, name: string, ...: any)
	ensure()
	local definition = Definitions[name]
	assert(definition and definition.Direction == "ToClient", `remote ToClient desconhecida: {name}`)
	remotes[name]:FireClient(player, ...)
end

function NetServer.On(name: string, handler: (player: Player, ...any) -> ())
	ensure()
	local definition = Definitions[name]
	assert(definition and definition.Direction == "ToServer", `remote ToServer desconhecida: {name}`)

	local validators: { Validators.Validator } = definition.Validators or {}
	local limiter = RateLimit.new(definition.MaxPerSecond or DEFAULT_MAX_PER_SECOND)
	limiters[name] = limiter

	remotes[name].OnServerEvent:Connect(function(player: Player, ...: any)
		local count = select("#", ...)
		if count ~= #validators then
			return
		end
		for index, validator in validators do
			if not validator((select(index, ...))) then
				return
			end
		end
		if not limiter:Allow(player.UserId, os.clock()) then
			return
		end
		handler(player, ...)
	end)
end

return NetServer
