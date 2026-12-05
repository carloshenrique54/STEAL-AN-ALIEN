--!strict
-- Regras puras da aparência (testáveis no Lune).

export type Loadout = {
	Tool: string,
	ToolColor: string,
	Pack: string,
	PackColor: string,
	-- O jogador já confirmou a escolha alguma vez.
	Chosen: boolean,
}

export type Options = {
	ToolById: { [string]: any },
	PackById: { [string]: any },
	ColorById: { [string]: any },
	Default: { Tool: string, ToolColor: string, Pack: string, PackColor: string },
}

local Logic = {}

function Logic.Valid(
	options: Options,
	tool: string,
	toolColor: string,
	pack: string,
	packColor: string
): boolean
	return options.ToolById[tool] ~= nil
		and options.ColorById[toolColor] ~= nil
		and options.PackById[pack] ~= nil
		and options.ColorById[packColor] ~= nil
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
		Chosen = data.Chosen == true,
	}
end

return Logic
