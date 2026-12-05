local Check = require("./lib/Check")
local Travel = require("../src/shared/Logic/Travel")

return function()
	local free = { Carrying = false, Pulling = false, Stunned = false, Cooldown = 0 }
	Check.that(Travel.Refusal(free) == nil, "livre pode teleportar")
	for _, name in { "Carrying", "Pulling", "Stunned" } do
		local state = table.clone(free);
		(state :: any)[name] = true
		Check.that(Travel.Refusal(state) ~= nil, `{name} não teleporta`)
	end
	local waiting = table.clone(free)
	waiting.Cooldown = 0.4
	Check.that(Travel.Refusal(waiting) == "Teleporte recarregando: 1 s.", "recarga arredonda para cima")
end
