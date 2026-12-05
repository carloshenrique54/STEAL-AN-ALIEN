--!strict
-- Menu e abertura "A Queda da Nave-Mãe" (docs/HISTORIA.md). Tempos em segundos.

export type Shot = {
	Id: string,
	Seconds: number,
	Caption: string?,
	-- Quem fala a legenda (nil = narração).
	Speaker: string?,
}

local Guide = "BIP"

local function shot(id: string, seconds: number, caption: string?, speaker: string?): Shot
	return table.freeze({ Id = id, Seconds = seconds, Caption = caption, Speaker = speaker })
end

return table.freeze({
	Title = "STEAL AN ALIEN!",
	-- Id da imagem enviada ("rbxassetid://..."; arte em assets/logo). Vazio = título em texto.
	Logo = "rbxassetid://130997205757383",
	Subtitle = "A Queda da Nave-Mãe",
	Guide = Guide,
	-- Enquanto está no menu, o laboratório não pode ser roubado, por no máximo isto desde a entrada.
	MenuProtectionSeconds = 60,
	-- O botão PULAR aparece depois disto.
	SkipAfterSeconds = 2,
	Shots = table.freeze({
		shot("Desert", 5, "Deserto da Área 51."),
		shot("Crash", 6),
		shot("Escape", 7, "A carga escapou."),
		shot("Lab", 6, "Chefe! Choveu alien!", Guide),
		shot("Rivals", 5, "E não fomos os únicos a ver.", Guide),
		shot("Chamber", 6, "Vamos encher essa câmara?", Guide),
	}),
})
