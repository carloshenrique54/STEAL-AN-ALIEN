--!strict
-- Tema da HUD (docs/HUD.md): plástico de brinquedo de laboratório, com contorno preto grosso.
-- Cores, tamanhos de texto, cantos e traços saem daqui.

local Theme = {}

Theme.Colors = table.freeze({
	-- Branco-gelo e cinza metálico.
	Surface = Color3.fromRGB(236, 242, 247),
	SurfaceRaised = Color3.fromRGB(196, 208, 222),
	Line = Color3.fromRGB(14, 16, 22),
	-- Também é o texto sobre o ciano, o verde e o amarelo.
	Text = Color3.fromRGB(20, 24, 36),
	TextMuted = Color3.fromRGB(74, 84, 108),
	Accent = Color3.fromRGB(0, 229, 255),
	Positive = Color3.fromRGB(150, 255, 90),
	Warning = Color3.fromRGB(255, 205, 40),
	Danger = Color3.fromRGB(255, 90, 90),
	-- Texto sobre cores variáveis (iscas, perigo), sempre com contorno preto.
	Light = Color3.fromRGB(255, 255, 255),
})

Theme.Font = Enum.Font.FredokaOne
Theme.TextSize = table.freeze({ Tiny = 12, Small = 14, Body = 16, Title = 20, Number = 32 })
-- Quanto um texto pode crescer com o "Tamanho do texto" do jogador (TextSizeController).
Theme.TextRoom = 4
Theme.Radius = table.freeze({ Small = UDim.new(0, 8), Large = UDim.new(0, 14), Round = UDim.new(0.5, 0) })
Theme.Stroke = table.freeze({ Thick = 3, Thin = 2 })
-- Altura do "lábio" preto embaixo dos botões: ao tocar, a face desce até ele.
Theme.Lip = 4

return table.freeze(Theme)
