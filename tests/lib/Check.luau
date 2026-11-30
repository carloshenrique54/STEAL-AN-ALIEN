-- Asserções mínimas para os testes Lune. Cada falha é contada; o runner encerra com erro se houver falhas.

local Check = { failures = 0, passes = 0 }

function Check.that(condition: boolean, message: string)
	if condition then
		Check.passes += 1
	else
		Check.failures += 1
		print(`  FALHOU: {message}`)
	end
end

function Check.near(a: number, b: number, message: string)
	Check.that(math.abs(a - b) < 1e-9, `{message} (obtido {a}, esperado {b})`)
end

return Check
