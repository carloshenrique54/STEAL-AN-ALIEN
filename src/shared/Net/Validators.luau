--!strict
-- Validadores de argumentos das remotes. Tudo que chega do cliente é tratado como suspeito.

export type Validator = (value: any) -> boolean

local Validators = {}

function Validators.String(maxLength: number): Validator
	return function(value)
		return type(value) == "string" and #value <= maxLength
	end
end

-- Número finito (rejeita NaN e infinito).
function Validators.Number(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

function Validators.Integer(min: number, max: number): Validator
	return function(value)
		return Validators.Number(value) and value == math.floor(value) and value >= min and value <= max
	end
end

-- Vector3 finito e (quase) unitário, usado para direções de mira.
function Validators.UnitVector3(value: any): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local magnitude = value.Magnitude
	return magnitude == magnitude and magnitude > 0.99 and magnitude < 1.01
end

function Validators.Boolean(value: any): boolean
	return type(value) == "boolean"
end

return Validators
