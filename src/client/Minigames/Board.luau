--!strict
-- As placas da captura, no desenho da carta: o quadro do puxão (figura do alien, nome, raridade,
-- área do desafio, barra e a dica do BIP), o selo de acerto ou erro e o cartaz do resultado. Só
-- desenho; quem manda é o MinigameController.

local TweenService = game:GetService("TweenService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
local BipFace = require(script.Parent.Parent.UI.BipFace)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)

local Colors = Theme.Colors

local INDICATOR_HEIGHT = 48
local FACE = 15

local Board = {}

-- Altura do quadro: no toque não há a linha das teclas.
Board.Height = 184
Board.TouchHeight = 138
Board.Width = 460
Board.MinWidth = 270

export type Spec = {
	SpeciesId: string,
	Name: string,
	Rarity: string,
	Color: Color3,
	Instruction: string,
	Keys: string,
}

export type Board = {
	Panel: Frame,
	-- Área livre do desafio (48 px de altura).
	Indicator: Frame,
	-- "PREPARE-SE!" e "VAI!", por cima do desafio.
	Overlay: TextLabel,
	Bar: Frame,
	Fill: Frame,
	Arrange: (touch: boolean) -> (),
}

local function box(parent: Instance, name: string): Frame
	return Plate.Box(parent, name, 0, 0, 0, 0)
end

-- A figura 3D do alien na moldura da raridade.
local function figure(parent: Instance, speciesId: string, color: Color3, shadow: boolean): Frame
	local art = Plate.Art(parent, "Art", color:Lerp(Plate.Background, 0.55), 10)
	Portrait.new(art, speciesId, shadow)
	return art
end

function Board.new(parent: Instance, spec: Spec): Board
	local panel = Kit.Panel(parent, "Panel", Plate.Background, Theme.Radius.Large)
	Accessibility.Backing(panel, 0.05)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(Board.MinWidth, 0)
	limit.MaxSize = Vector2.new(Board.Width, math.huge)
	limit.Parent = panel

	local art = figure(panel, spec.SpeciesId, spec.Color, false)

	local tab = box(panel, "NameTab")
	Plate.Paint(tab, Plate.Slot, 10, spec.Color, Theme.Stroke.Thin)
	local name = Plate.Words(tab, "Name", spec.Name, 22, Colors.Light)
	name.Position = UDim2.fromOffset(8, 2)
	name.Size = UDim2.new(1, -16, 1, -4)
	name.TextXAlignment = Enum.TextXAlignment.Left
	Kit.Inked(name)

	local chip = Plate.Art(panel, "Rarity", spec.Color, 8)
	local rarity = Plate.Words(chip, "Label", spec.Rarity, Theme.TextSize.Small, Colors.Light)
	rarity.Position = UDim2.fromOffset(5, 2)
	rarity.Size = UDim2.new(1, -10, 1, -4)
	rarity.ZIndex = 2
	Kit.Inked(rarity)

	local arena = box(panel, "Arena")
	Plate.Paint(arena, Plate.Slot, 10, nil, Theme.Stroke.Thin)
	local indicator = box(arena, "Indicator")
	indicator.AnchorPoint = Vector2.new(0, 0.5)
	indicator.Position = UDim2.new(0, 8, 0.5, 0)
	indicator.Size = UDim2.new(1, -16, 0, INDICATOR_HEIGHT)
	local overlay = Plate.Words(arena, "Ready", "PREPARE-SE!", 28, Colors.Warning)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 5
	overlay.BackgroundColor3 = Plate.Slot
	Accessibility.Backing(overlay, 0.1)
	Kit.Corner(overlay, UDim.new(0, 10))
	local ink = Instance.new("UIStroke")
	ink.Color = Colors.Line
	ink.Thickness = Theme.Stroke.Thin
	ink.Parent = overlay

	local bar = box(panel, "PullBar")
	Plate.Paint(bar, Plate.Slot, 8, nil, Theme.Stroke.Thin)
	local fill = box(bar, "Fill")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundTransparency = 0
	Kit.Corner(fill, UDim.new(0, 8))

	local tip = Kit.Panel(panel, "Tip", Colors.Warning, Theme.Radius.Small)
	local face = BipFace.new(tip)
	face.AnchorPoint = Vector2.new(0, 1)
	face.Position = UDim2.new(0, 7, 1, 0)
	face.Size = UDim2.fromOffset(FACE, FACE + BipFace.Extra)
	local instruction = Plate.Words(tip, "Instruction", spec.Instruction, Theme.TextSize.Small, Colors.Text)
	local keys = Plate.Words(tip, "Keys", spec.Keys, Theme.TextSize.Tiny, Colors.Text)

	local function place(target: GuiObject, position: UDim2, size: UDim2)
		target.Position = position
		target.Size = size
	end

	local function arrange(touch: boolean)
		local pad = if touch then 8 else 10
		local side = if touch then 66 else 100
		local tall = if touch then 78 else 100
		local x = pad + side + pad
		local head = if touch then 22 else 30
		local chipWidth = if touch then 72 else 92
		place(art, UDim2.fromOffset(pad, pad), UDim2.fromOffset(side, tall))
		place(tab, UDim2.fromOffset(x, pad), UDim2.new(1, -(x + chipWidth + pad * 2), 0, head))
		place(chip, UDim2.new(1, -(chipWidth + pad), 0, pad + 2), UDim2.fromOffset(chipWidth, head - 4))
		local top = pad + head + 4
		place(arena, UDim2.fromOffset(x, top), UDim2.new(1, -(x + pad), 0, pad + tall - top))
		local barY = pad + tall + (if touch then 5 else 8)
		local barHeight = if touch then 8 else 12
		place(bar, UDim2.fromOffset(pad, barY), UDim2.new(1, -pad * 2, 0, barHeight))
		local tipY = barY + barHeight + (if touch then 6 else 8)
		local tipHeight = if touch then 24 else 38
		place(tip, UDim2.fromOffset(pad, tipY), UDim2.new(1, -pad * 2, 0, tipHeight))
		-- No toque a faixa é baixa: sem a carinha do BIP e sem as teclas.
		face.Visible = not touch
		keys.Visible = not touch
		local left = if touch then 8 else FACE + 16
		place(
			instruction,
			UDim2.fromOffset(left, 2),
			UDim2.new(1, -(left + 8), 0, if touch then tipHeight - 4 else 19)
		)
		place(keys, UDim2.fromOffset(left, 21), UDim2.new(1, -(left + 8), 0, 15))
	end
	arrange(false)

	return {
		Panel = panel,
		Indicator = indicator,
		Overlay = overlay,
		Bar = bar,
		Fill = fill,
		Arrange = arrange,
	}
end

-- Entra com um pulo, fica um instante e sai.
local function fleeting(target: GuiObject, seconds: number)
	local scale = Instance.new("UIScale")
	scale.Parent = target
	local still = Accessibility.ReducedMotion()
	if not still then
		scale.Scale = 0.4
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	task.delay(seconds, function()
		if not target.Parent then
			return
		end
		if not still then
			TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 }):Play()
			task.wait(0.15)
		end
		target:Destroy()
	end)
end

-- O selo de acerto (visto) ou erro (xis) durante o desafio.
function Board.Stamp(parent: Instance, word: string, good: boolean, position: UDim2, seconds: number)
	local stamp =
		Kit.Panel(parent, "Stamp", if good then Colors.Positive else Colors.Danger, Theme.Radius.Small)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.Position = position
	stamp.Size = UDim2.fromOffset(170, 44)
	stamp.Rotation = if good then -4 else 4
	local mark = Icons.new(stamp, if good then "Check" else "Close", UDim2.fromOffset(28, 28))
	mark.Position = UDim2.fromOffset(10, 8)
	local words = Plate.Words(stamp, "Word", word, 24, Colors.Light)
	words.Position = UDim2.fromOffset(44, 5)
	words.Size = UDim2.new(1, -52, 1, -10)
	Kit.Inked(words)
	fleeting(stamp, seconds)
end

export type Result = {
	SpeciesId: string,
	Name: string,
	Color: Color3,
	Headline: string,
	Detail: string,
	Captured: boolean,
	-- Captura sem erro: a faixa do nome vem dourada.
	Perfect: boolean,
}

local WIN = Color3.fromRGB(34, 190, 84)
local LOSE = Color3.fromRGB(214, 48, 56)
local FADE_SECONDS = 0.25
local BAND = 150
local ART = 176
local RAYS = 12
local SPARKS = 22

local function sheet(parent: Instance, name: string, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function fade(target: GuiObject, to: number, seconds: number)
	TweenService:Create(target, TweenInfo.new(seconds), { BackgroundTransparency = to }):Play()
end

-- Papel picado saindo de trás do alien capturado.
local function sparks(parent: Instance, origin: UDim2)
	local palette = { Colors.Warning, Colors.Light, Colors.Accent, Color3.fromRGB(140, 255, 140) }
	for index = 1, SPARKS do
		local angle = (index / SPARKS) * math.pi * 2
		local reach = 150 + (index % 4) * 55
		local piece = sheet(parent, "Spark", palette[index % #palette + 1], 0)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = origin
		piece.Size = UDim2.fromOffset(10 + index % 3 * 4, 14)
		piece.Rotation = index * 37
		piece.ZIndex = 3
		TweenService:Create(piece, TweenInfo.new(0.8, Enum.EasingStyle.Quad), {
			Position = origin + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach * 0.8),
			Rotation = index * 37 + 220,
			BackgroundTransparency = 1,
		}):Play()
	end
end

-- O fim do puxão: a tela fica verde (capturado) ou vermelha (fugiu), com o alien parado no meio
-- (em sombra, se fugiu), o que aconteceu e o bônus. Não segura toques.
function Board.Result(playerGui: Instance, result: Result, seconds: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureResult"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 3
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Parent = playerGui

	local still = Accessibility.ReducedMotion()
	local color = if result.Captured then WIN else LOSE
	local deep = color:Lerp(Colors.Line, 0.45)
	local wash = sheet(gui, "Wash", color, 0.45)

	local center = UDim2.fromScale(0.5, 0.45)
	-- Raios parados atrás do alien, só na vitória.
	if result.Captured then
		for index = 1, RAYS do
			local ray = sheet(gui, "Ray", Colors.Light, 0.82)
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = center
			ray.Size = UDim2.new(0, 26, 1.6, 0)
			ray.Rotation = index * (180 / RAYS)
		end
	end

	local band = sheet(gui, "Band", deep, 0)
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.Position = center + UDim2.fromOffset(0, 36)
	band.Size = UDim2.new(1, 0, 0, BAND)
	Accessibility.Backing(band, 0.08)
	band.ZIndex = 2

	local art = figure(gui, result.SpeciesId, result.Color, not result.Captured)
	art.AnchorPoint = Vector2.new(0.5, 1)
	art.Position = center + UDim2.fromOffset(0, 52)
	art.Size = UDim2.fromOffset(ART, ART)
	art.ZIndex = 4

	local function line(name: string, content: string, y: number, height: number, tint: Color3): TextLabel
		local label = Plate.Words(band, name, content, height, tint)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, y)
		label.Size = UDim2.new(1, -32, 0, height)
		return label
	end
	local headline = line("Headline", result.Headline, 20, 54, Colors.Light)
	Kit.Inked(headline)
	if result.Perfect then
		headline.TextColor3 = Colors.Warning
	end
	Kit.Inked(line("Name", result.Name, 78, 30, result.Color:Lerp(Colors.Light, 0.5)))
	line("Detail", result.Detail, 114, 22, Colors.Light)

	if not still then
		-- Clarão na entrada, o alien chega de um salto e o papel picado estoura.
		wash.BackgroundColor3 = Colors.Light
		wash.BackgroundTransparency = 0.1
		TweenService:Create(wash, TweenInfo.new(FADE_SECONDS), {
			BackgroundColor3 = color,
			BackgroundTransparency = 0.45,
		}):Play()
		Plate.Pop(art)
		if result.Captured then
			sparks(gui, center + UDim2.fromOffset(0, -36))
		end
	end

	task.delay(seconds, function()
		if not still then
			fade(wash, 1, FADE_SECONDS)
			TweenService:Create(
				band,
				TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = center + UDim2.new(1, 0, 0, 36) }
			):Play()
			art.Visible = false
			for _, child in gui:GetChildren() do
				if child.Name == "Ray" then
					child:Destroy()
				end
			end
			task.wait(FADE_SECONDS)
		end
		gui:Destroy()
	end)
end

return Board
