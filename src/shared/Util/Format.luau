--!strict
-- Formatação de números grandes (GDD seção 12): 1,5K, 2,3M, 4,1B, 1T.
-- Usa ponto decimal internamente; o separador de exibição é a vírgula.

local Format = {}

local SUFFIXES: { { Limit: number, Suffix: string } } = {
	{ Limit = 1e12, Suffix = "T" },
	{ Limit = 1e9, Suffix = "B" },
	{ Limit = 1e6, Suffix = "M" },
	{ Limit = 1e3, Suffix = "K" },
}

-- Trunca (nunca arredonda para cima) para não mostrar mais Gosma do que o jogador tem.
local function truncate(value: number, decimals: number): number
	local factor = 10 ^ decimals
	return math.floor(value * factor + 1e-9) / factor
end

local function withComma(value: number, decimals: number): string
	local text = string.format(`%.{decimals}f`, value)
	if decimals > 0 then
		text = string.gsub(text, "%.?0+$", "")
	end
	return (string.gsub(text, "%.", ","))
end

function Format.Number(value: number): string
	if value ~= value then
		return "0"
	end
	if value < 0 then
		return "-" .. Format.Number(-value)
	end
	if value == math.huge then
		return "∞"
	end
	if value < 1000 then
		return withComma(truncate(value, 0), 0)
	end
	for _, entry in SUFFIXES do
		if value >= entry.Limit then
			return withComma(truncate(value / entry.Limit, 1), 1) .. entry.Suffix
		end
	end
	return withComma(value, 0)
end

-- "mm:ss" para durações curtas.
function Format.Duration(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

-- Maiúsculas com os acentos do português (string.upper só converte letras sem acento).
local ACCENTS: { { string } } = {
	{ "á", "Á" },
	{ "à", "À" },
	{ "â", "Â" },
	{ "ã", "Ã" },
	{ "é", "É" },
	{ "ê", "Ê" },
	{ "í", "Í" },
	{ "ó", "Ó" },
	{ "ô", "Ô" },
	{ "õ", "Õ" },
	{ "ú", "Ú" },
	{ "ç", "Ç" },
}

function Format.Upper(text: string): string
	local result = string.upper(text)
	for _, pair in ACCENTS do
		result = string.gsub(result, pair[1], pair[2])
	end
	return result
end

return Format
