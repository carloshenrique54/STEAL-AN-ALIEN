--!strict
-- Detector (GDD seção 9): alcance do sinal por nível (30 → 60 → 100 studs; níveis na Etapa 5).
-- Só rochas com alien dão sinal. Dois jeitos de mostrar: o bipe, que acelera conforme o jogador
-- se aproxima, ou o radar na tela. O som liga e desliga à parte.

return table.freeze({
	RangeByLevel = table.freeze({ 30, 60, 100 }),
	-- Intervalo entre bipes na borda do alcance e colado no esconderijo.
	SlowestBeepSeconds = 1.2,
	FastestBeepSeconds = 0.12,
	-- Radar: tempo de uma volta da varredura e tamanho na tela (pixels).
	RadarSweepSeconds = 1.6,
	RadarSize = 150,
	RadarTouchSize = 92,
})
