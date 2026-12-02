--!strict
-- Detector (GDD seção 9): alcance do sinal por nível (30 → 60 → 100 studs; níveis na Etapa 5).
-- O bipe acelera conforme o jogador se aproxima do esconderijo.

return table.freeze({
	RangeByLevel = table.freeze({ 30, 60, 100 }),
	-- Intervalo entre bipes na borda do alcance e colado no esconderijo.
	SlowestBeepSeconds = 1.2,
	FastestBeepSeconds = 0.12,
})
