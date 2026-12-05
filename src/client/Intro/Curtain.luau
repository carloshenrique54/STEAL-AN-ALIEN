--!strict
-- Cortina preta para trocar de cena (menu, abertura, jogo) sem pulos de câmera.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Takeover = require(script.Parent.Takeover)

local frame: Frame? = nil

local function curtain(): Frame
	if frame then
		return frame
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "IntroCurtain"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui:SetAttribute(Takeover.Attribute, true)
	local new = Instance.new("Frame")
	new.Size = UDim2.fromScale(1, 1)
	new.BackgroundColor3 = Color3.new(0, 0, 0)
	new.BackgroundTransparency = 1
	new.BorderSizePixel = 0
	new.Visible = false
	new.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	frame = new
	return new
end

-- Só o último pedido decide se a cortina continua na tela (um pulo cancela o anterior).
local latest = 0

local function fade(target: number, seconds: number)
	local new = curtain()
	latest += 1
	local mine = latest
	new.Visible = true
	local tween = TweenService:Create(new, TweenInfo.new(seconds), { BackgroundTransparency = target })
	tween:Play()
	tween.Completed:Wait()
	if mine == latest then
		new.Visible = target < 1
	end
end

local Curtain = {}

-- Escurece a tela (espera terminar).
function Curtain.Close(seconds: number)
	fade(0, seconds)
end

-- Revela a cena (espera terminar).
function Curtain.Open(seconds: number)
	fade(1, seconds)
end

return Curtain
