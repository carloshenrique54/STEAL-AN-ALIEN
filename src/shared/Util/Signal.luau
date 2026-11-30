--!strict
-- Sinal simples para eventos entre módulos do mesmo lado (servidor ou cliente).

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { (T...) -> () } = {}

	local self = {}

	function self.Connect(_: Signal<T...>, handler: (T...) -> ()): Connection
		table.insert(handlers, handler)
		local connected = true
		local connection = {}
		function connection.Disconnect(_: Connection)
			if not connected then
				return
			end
			connected = false
			local index = table.find(handlers, handler)
			if index then
				table.remove(handlers, index)
			end
		end
		return connection :: Connection
	end

	function self.Fire(_: Signal<T...>, ...: T...)
		for _, handler in table.clone(handlers) do
			task.spawn(handler, ...)
		end
	end

	return self :: Signal<T...>
end

return Signal
