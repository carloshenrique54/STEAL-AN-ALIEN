--!strict
-- Lista de controles do teclado e mouse: botão no canto inferior esquerdo (tecla H).
-- No toque não aparece, porque lá os botões já estão na tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
local InputMode = require(script.Parent.Parent.State.InputMode)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(20, 24, 36)
local ROW_HEIGHT = 20

-- Manter em dia com os atalhos dos outros controllers e dos ProximityPrompts.
local CONTROLS = {
	{ "Clique no alien / F", "Capturar o alien" },
	{ "E / mouse", "Puxar (segurar ou tocar)" },
	{ "Q e E", "Cabo de guerra: os lados" },
	{ "1, 2 e 3", "Cadê ele?: escolher o ponto" },
	{ "G", "Jogar isca" },
	{ "T", "Trocar de isca" },
	{ "B", "Loja (iscas e radar)" },
	{ "V", "Radar: tirar ou guardar" },
	{ "M", "Detector: bipe ligado ou não" },
	{ "P", "Configurações" },
	{ "L", "Laboratório" },
	{ "K", "Catálogo de espécies" },
	{ "E (perto do painel)", "Coletar e descarregar" },
	{ "X (segurar)", "Vender alien da câmara" },
	{ "C (segurar)", "Selar ou tirar o selo" },
	{ "E (perto da máquina)", "Mutar um alien" },
	{ "E (botão vermelho)", "Trancar a porta" },
	{ "E (segurar, na rival)", "Roubar um alien" },
	{ "E (câmara livre)", "Colocar o alien roubado" },
	{ "R", "Bastão Atordoante" },
	{ "H", "Abrir e fechar esta lista" },
}

local ControlsController = {}

function ControlsController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent, peek = Fusion.Children, Fusion.OnEvent, Fusion.peek

	local open = scope:Value(false)
	local touchButtons = scope:Value(false)
	InputMode.Observe(function(value)
		touchButtons:set(value)
	end)

	local function toggle()
		open:set(not peek(open))
	end

	local function cell(text: string, position: number, width: number, color: Color3)
		return scope:New("TextLabel")({
			Position = UDim2.fromScale(position, 0),
			Size = UDim2.fromScale(width, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			Text = text,
		})
	end

	local rows: { any } = {
		scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
		scope:New("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
		scope:New("UIPadding")({
			PaddingTop = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
	}
	for index, control in CONTROLS do
		table.insert(
			rows,
			scope:New("Frame")({
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundTransparency = 1,
				[Children] = {
					cell(control[1], 0, 0.48, CYAN),
					cell(control[2], 0.5, 0.5, Color3.new(1, 1, 1)),
				},
			})
		)
	end

	local panel = scope:New("Frame")({
		Name = "ControlsPanel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -68),
		Size = UDim2.fromOffset(400, #CONTROLS * ROW_HEIGHT + 20),
		BackgroundColor3 = PANEL,
		Visible = scope:Computed(function(use)
			return use(open) and not use(touchButtons)
		end),
		[Children] = rows :: any,
	})
	Accessibility.Backing(panel :: any, 0.15)
	-- As duas colunas não aguentam a folga inteira de texto.
	panel:SetAttribute("TextRoom", 2)

	local gui = scope:New("ScreenGui")({
		Name = "ControlsHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = { panel },
	})

	local button = Kit.Button(gui, "ControlsButton", Theme.Colors.Surface, Theme.Radius.Large)
	scope:Hydrate(button.Root)({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.fromOffset(160, 44),
		Visible = scope:Computed(function(use)
			return not use(touchButtons)
		end),
		[OnEvent("Activated")] = toggle,
	})
	local words = Kit.Label(button.Face, "Label", "CONTROLES (H)", Theme.TextSize.Body, Theme.Colors.Text)
	words.Size = UDim2.fromScale(1, 1)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			toggle()
		end
	end)
end

return ControlsController
