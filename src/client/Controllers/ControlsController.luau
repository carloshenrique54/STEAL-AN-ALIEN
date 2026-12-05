--!strict
-- Controles, aba do menu do relógio (tecla H): no teclado e mouse, as teclas; no toque, o que cada
-- botão da tela faz. Também é dono do botão MENU (M) no canto inferior esquerdo, que só aparece no
-- teclado (no toque há o botão RELÓGIO no alto).

local Players = game:GetService("Players")

local InputMode = require(script.Parent.Parent.State.InputMode)
local IntroState = require(script.Parent.Parent.State.Intro)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ROW_HEIGHT = 30
local KEY_SHARE = 0.44

-- Manter em dia com os atalhos dos outros controllers e dos ProximityPrompts.
local KEYBOARD: { { string } } = {
	{ "M", "Abrir e fechar o menu" },
	{ "Shift (segurar)", "Correr" },
	{ "Clique no alien / F", "Capturar o alien" },
	{ "E / mouse", "Puxar (segurar ou tocar)" },
	{ "Q e E", "Cabo de guerra: os lados" },
	{ "1, 2 e 3", "Cadê ele?: escolher o ponto" },
	{ "G", "Jogar isca" },
	{ "T", "Trocar de isca" },
	{ "B", "Loja (iscas e radar)" },
	{ "V", "Radar: tirar ou guardar" },
	{ "E (no computador)", "Laboratório e aparência" },
	{ "K", "Menu: catálogo" },
	{ "P", "Menu: configurações" },
	{ "H", "Menu: controles" },
	{ "E (perto do painel)", "Coletar e descarregar" },
	{ "X (segurar)", "Vender alien da câmara" },
	{ "C (segurar)", "Selar ou tirar o selo" },
	{ "E (perto da máquina)", "Mutar um alien" },
	{ "E (botão vermelho)", "Trancar a porta" },
	{ "E (segurar, na rival)", "Roubar um alien" },
	{ "E (câmara livre)", "Colocar o alien roubado" },
	{ "R", "Bastão Atordoante" },
	{ "Botões à esquerda", "Teleporte: base e mercadores" },
}

local TOUCH: { { string } } = {
	{ "RELÓGIO", "Este menu" },
	{ "Computador da base", "Laboratório e aparência" },
	{ "LOJA", "Iscas e radar" },
	{ "BASE, SUCATA, COMETA", "Teleporte" },
	{ "Botão das setas", "Correr (liga e desliga)" },
	{ "Botão do Arpão", "Capturar o alien" },
	{ "Botões do puxão", "Puxar conforme o desafio" },
	{ "Botão da Isca", "Jogar; o menor troca de isca" },
	{ "Botão do Bastão", "Aparece com um ladrão perto" },
	{ "Aviso na tela", "Tocar ou segurar: coletar, vender, mutar, roubar" },
	{ "Radar", "Tocar guarda; o botão pequeno traz de volta" },
}

local player = Players.LocalPlayer

local ControlsController = {}

local function build(content: Frame): Watch.View
	local list = Window.List(content, 0, 0)
	list.Position = UDim2.fromOffset(0, 0)
	list.Size = UDim2.fromScale(1, 1)
	list.ScrollBarImageColor3 = Plate.Soft

	local function fill(touch: boolean)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local controls = KEYBOARD
		if touch then
			controls = TOUCH
		end
		for index, control in controls do
			local row = Instance.new("Frame")
			row.Name = `Control{index}`
			row.LayoutOrder = index
			row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
			Plate.Paint(row, Plate.Sheet, 8, nil, Theme.Stroke.Thin)
			row.Parent = list
			local key = Plate.Words(row, "Key", control[1], Theme.TextSize.Small, Colors.Accent)
			key.Position = UDim2.fromOffset(10, 2)
			key.Size = UDim2.new(KEY_SHARE, -14, 1, -4)
			key.TextXAlignment = Enum.TextXAlignment.Left
			local does = Plate.Words(row, "Does", control[2], Theme.TextSize.Small, Colors.Light)
			does.Position = UDim2.new(KEY_SHARE, 0, 0, 2)
			does.Size = UDim2.new(1 - KEY_SHARE, -8, 1, -4)
			does.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	InputMode.Observe(fill)

	return {
		Bip = function()
			return "Esqueceu um botão? Está tudo anotado aqui, chefe."
		end,
	}
end

local function menuButton()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlsHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local button = Kit.Button(gui, "MenuButton", Colors.Surface, Theme.Radius.Large)
	button.Root.AnchorPoint = Vector2.new(0, 1)
	button.Root.Position = UDim2.new(0, 16, 1, -16)
	button.Root.Size = UDim2.fromOffset(160, 44)
	local words = Kit.Label(button.Face, "Label", "MENU (M)", Theme.TextSize.Body, Colors.Text)
	words.Size = UDim2.fromScale(1, 1)
	button.Root.Activated:Connect(function()
		if not IntroState.IsActive() then
			Watch.Toggle(nil)
		end
	end)
	InputMode.Observe(function(touch)
		button.Root.Visible = not touch
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

function ControlsController:Start()
	Watch.Add({ Id = "Controls", Label = "CONTROLES", Order = 3, Build = build })
	menuButton()
end

return ControlsController
