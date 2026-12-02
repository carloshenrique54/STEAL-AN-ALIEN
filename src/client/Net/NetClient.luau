--!strict
-- Lado cliente do Net. O cliente só envia intenções; o servidor valida tudo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Definitions = require(ReplicatedStorage.Shared.Net.Definitions)

local NetClient = {}

local function getRemote(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Registra o handler de uma remote ToClient (espera a remote existir sem travar o chamador).
function NetClient.On(name: string, handler: (...any) -> ())
	local definition = Definitions[name]
	assert(definition and definition.Direction == "ToClient", `remote ToClient desconhecida: {name}`)
	task.spawn(function()
		getRemote(name).OnClientEvent:Connect(handler)
	end)
end

function NetClient.Send(name: string, ...: any)
	local definition = Definitions[name]
	assert(definition and definition.Direction == "ToServer", `remote ToServer desconhecida: {name}`)
	getRemote(name):FireServer(...)
end

return NetClient
