--!strict
-- O que um script lembra de cada Instance fica numa tabela comum, esquecido quando ela sai do jogo.
-- Nunca usar tabela com chave fraca para isso: o Luau descarta a entrada com o objeto ainda vivo, e
-- o que estava guardado (pose, estado, peças criadas) recomeça do nada no meio da animação.

local watching: { [Instance]: { [{ [any]: any }]: boolean } } = {}

local InstanceMemory = {}

-- Chamar ao guardar `map[instance]`; repetir a chamada não faz mal.
function InstanceMemory.Watch(map: { [any]: any }, instance: Instance)
	local maps = watching[instance]
	if maps then
		maps[map] = true
		return
	end
	local own: { [{ [any]: any }]: boolean } = { [map] = true }
	watching[instance] = own
	-- Pode ser guardada antes de entrar no jogo: só esquece quem entrou e saiu, ou foi destruída.
	local entered = instance:IsDescendantOf(game)
	local connections: { RBXScriptConnection } = {}
	local function forget()
		for known in own do
			known[instance] = nil
		end
		watching[instance] = nil
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	table.insert(connections, instance.Destroying:Connect(forget))
	table.insert(
		connections,
		instance.AncestryChanged:Connect(function()
			if instance:IsDescendantOf(game) then
				entered = true
			elseif entered then
				forget()
			end
		end)
	)
end

return InstanceMemory
