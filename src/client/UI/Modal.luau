--!strict
-- Janelas (Laboratório, Loja, Catálogo, listas e ganhos offline): ficam por cima do HUD, com um
-- véu atrás que segura os toques e fecha ao ser tocado, uma aberta por vez. Um puxão ou um alarme
-- de roubo que comece fecha a janela.

local RunService = game:GetService("RunService")

local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)

-- Acima do HUD e dos avisos; abaixo das Configurações e do menu.
local DISPLAY_ORDER = 10
local VEIL_TRANSPARENCY = 0.4
-- O véu passa das bordas para cobrir também a faixa do topo, fora da área segura.
local OVERSHOOT = 200

export type Modal = {
	-- Onde o dono põe o painel, com ZIndex padrão (o véu fica abaixo).
	Gui: ScreenGui,
	-- Abre se estiver fechada (durante um puxão não abre).
	Open: () -> (),
	Toggle: () -> (),
	Close: () -> (),
}

local Modal = {}

-- Lado do botão de fechar: o mínimo para o dedo.
Modal.CloseSize = 44

local current: Modal? = nil
local watching = false

local function watch()
	if watching then
		return
	end
	watching = true
	local busy = false
	RunService.Heartbeat:Connect(function()
		local now = PullState.IsActive() or TheftState.IsAlert()
		-- Só quando começa: com o alarme já tocando, o jogador ainda pode abrir a janela.
		if now and not busy and current then
			current.Close()
		end
		busy = now
	end)
end

-- `configure` mexe na tela antes de ela entrar no PlayerGui (ordem e atributos).
function Modal.new(name: string, parent: Instance, configure: ((gui: ScreenGui) -> ())?): Modal
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = DISPLAY_ORDER
	gui.Enabled = false

	local veil = Instance.new("TextButton")
	veil.Name = "Veil"
	veil.AutoButtonColor = false
	veil.Selectable = false
	veil.Text = ""
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = Color3.new(0, 0, 0)
	veil.BackgroundTransparency = VEIL_TRANSPARENCY
	veil.Position = UDim2.fromOffset(-OVERSHOOT, -OVERSHOOT)
	veil.Size = UDim2.new(1, OVERSHOOT * 2, 1, OVERSHOOT * 2)
	veil.ZIndex = 0
	veil.Parent = gui
	if configure then
		configure(gui)
	end
	gui.Parent = parent

	local self: Modal
	local function close()
		gui.Enabled = false
		if current == self then
			current = nil
		end
	end
	local function open()
		if gui.Enabled or PullState.IsActive() then
			return
		end
		if current then
			current.Close()
		end
		current = self
		gui.Enabled = true
	end
	local function toggle()
		if gui.Enabled then
			close()
		else
			open()
		end
	end
	self = { Gui = gui, Open = open, Toggle = toggle, Close = close }
	veil.Activated:Connect(close)
	watch()
	return self
end

return Modal
