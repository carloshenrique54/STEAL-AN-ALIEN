--!strict
-- Regras puras da aparência (testáveis no Lune).

export type Choice = {
	Tool: string,
	ToolColor: string,
	Pack: string,
	PackColor: string,
	Watch: string,
	WatchColor: string,
}

export type Loadout = Choice & {
	-- O jogador já confirmou a escolha alguma vez.
	Chosen: boolean,
}

export type Options = {
	ToolById: { [string]: any },
	PackById: { [string]: any },
	WatchById: { [string]: any },
	ColorById: { [string]: any },
	Default: Choice,
}

local Logic = {}

function Logic.Valid(options: Options, choice: Choice): boolean
	return options.ToolById[choice.Tool] ~= nil
		and options.ColorById[choice.ToolColor] ~= nil
		and options.PackById[choice.Pack] ~= nil
		and options.ColorById[choice.PackColor] ~= nil
		and options.WatchById[choice.Watch] ~= nil
		and options.ColorById[choice.WatchColor] ~= nil
end

-- O que está salvo, com o padrão no lugar do que não existe mais.
function Logic.Sanitize(options: Options, saved: { [string]: any }?): Loadout
	local data: { [string]: any } = saved or {}
	local function pick(known: { [string]: any }, value: any, fallback: string): string
		return if type(value) == "string" and known[value] ~= nil then value else fallback
	end
	local default = options.Default
	return {
		Tool = pick(options.ToolById, data.Tool, default.Tool),
		ToolColor = pick(options.ColorById, data.ToolColor, default.ToolColor),
		Pack = pick(options.PackById, data.Pack, default.Pack),
		PackColor = pick(options.ColorById, data.PackColor, default.PackColor),
		Watch = pick(options.WatchById, data.Watch, default.Watch),
		WatchColor = pick(options.ColorById, data.WatchColor, default.WatchColor),
		Chosen = data.Chosen == true,
	}
end

return Logic
