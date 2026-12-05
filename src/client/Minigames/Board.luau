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
	HeadlineColor: Color3,
	Detail: string,
	Captured: boolean,
}

-- O cartaz do fim do puxão: o alien (em sombra, se fugiu), o que aconteceu e o bônus.
function Board.Result(parent: Instance, result: Result, position: UDim2, seconds: number)
	local card = Kit.Panel(parent, "Result", Plate.Background, Theme.Radius.Large)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = position
	card.Size = UDim2.fromOffset(360, 108)
	local art = figure(card, result.SpeciesId, result.Color, not result.Captured)
	art.Position = UDim2.fromOffset(10, 10)
	art.Size = UDim2.fromOffset(88, 88)

	local function line(name: string, content: string, y: number, height: number, tint: Color3): TextLabel
		local label = Plate.Words(card, name, content, height, tint)
		label.Position = UDim2.fromOffset(110, y)
		label.Size = UDim2.new(1, -120, 0, height)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	local headline = line("Headline", result.Headline, 14, 30, result.HeadlineColor)
	Kit.Inked(headline)
	-- Inked clareia a letra; a cor do resultado volta por cima do contorno.
	headline.TextColor3 = result.HeadlineColor
	line("Name", result.Name, 48, 22, result.Color:Lerp(Colors.Light, 0.35))
	line("Detail", result.Detail, 74, 18, Plate.Soft)
	fleeting(card, seconds)
	if result.Captured then
		Plate.Pop(art)
	end
end

return Board
