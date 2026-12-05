--!strict
-- Preferências do jogador nos ajustes do Roblox (docs/HUD.md, passo 6). O tamanho do texto não
-- passa por aqui: o motor aumenta sozinho e o TextSizeController põe o teto.
--
-- "Menos movimento" tira o movimento da interface, da câmera e os clarões de tela; o que é sinal
-- de jogo no mundo (alien, rocha, cabo) continua.
--
-- No Studio, os atributos DebugReducedMotion (boolean) e DebugTransparency (0 a 1) no Player,
-- postos pelo cliente, valem no lugar dos ajustes, que um script não pode mudar.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MOTION_TEST = "DebugReducedMotion"
local TRANSPARENCY_TEST = "DebugTransparency"

local studio = RunService:IsStudio()

local Accessibility = {}

local function forced(name: string): any
	return if studio then Players.LocalPlayer:GetAttribute(name) else nil
end

function Accessibility.ReducedMotion(): boolean
	local test = forced(MOTION_TEST)
	if type(test) == "boolean" then
		return test
	end
	return GuiService.ReducedMotionEnabled
end

-- A transparência que um fundo desenhado com `base` deve ter: o jogador vai de 1 (como foi
-- desenhado) a 0 (opaco).
function Accessibility.Transparency(base: number): number
	local test = forced(TRANSPARENCY_TEST)
	return base * if type(test) == "number" then math.clamp(test, 0, 1) else GuiService.PreferredTransparency
end

-- Fundo atrás de texto, que acompanha a preferência enquanto existir.
function Accessibility.Backing(object: GuiObject, base: number)
	local function apply()
		object.BackgroundTransparency = Accessibility.Transparency(base)
	end
	apply()
	local connections = {
		GuiService:GetPropertyChangedSignal("PreferredTransparency"):Connect(apply),
	}
	if studio then
		table.insert(
			connections,
			Players.LocalPlayer:GetAttributeChangedSignal(TRANSPARENCY_TEST):Connect(apply)
		)
	end
	object.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
end

return Accessibility
