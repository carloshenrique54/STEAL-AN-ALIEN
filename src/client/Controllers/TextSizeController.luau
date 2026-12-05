--!strict
-- "Tamanho do texto" dos ajustes do Roblox (docs/HUD.md, passo 6). O motor soma pontos a todo
-- texto que não é TextScaled (14 no maior), mais do que a interface de um celular comporta. Aqui
-- cada texto do PlayerGui ganha um teto: o tamanho desenhado mais Theme.TextRoom. Quem tem espaço
-- pede outra folga com o atributo TextRoom nele ou num pai.

local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent.UI.Theme)

local ATTRIBUTE = "TextRoom"

local TextSizeController = {}

local function roomFor(label: Instance): number
	local current: Instance? = label
	while current do
		local room = current:GetAttribute(ATTRIBUTE)
		if type(room) == "number" then
			return room
		end
		current = current.Parent
	end
	return Theme.TextRoom
end

local function limit(label: TextLabel | TextButton | TextBox)
	-- Texto escalado ignora o ajuste, e quem já tem teto próprio decidiu o dele.
	if label.TextScaled or label:FindFirstChildOfClass("UITextSizeConstraint") then
		return
	end
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.Name = ATTRIBUTE
	local function apply()
		constraint.MaxTextSize = math.floor(label.TextSize) + roomFor(label)
	end
	apply()
	constraint.Parent = label
	local watch = label:GetPropertyChangedSignal("TextSize"):Connect(apply)
	constraint.Destroying:Once(function()
		watch:Disconnect()
	end)
end

local function consider(instance: Instance)
	if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		-- Depois deste quadro, para quem põe no PlayerGui antes de terminar de montar a peça.
		task.defer(function()
			if instance.Parent then
				limit(instance :: any)
			end
		end)
	end
end

function TextSizeController:Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(consider)
	for _, instance in playerGui:GetDescendants() do
		consider(instance)
	end
end

return TextSizeController
