--!strict
-- Computador do Laboratório: o dono usa o monitor da própria base para abrir a janela (LabOpen).
-- Os serviços que vendem pelo Laboratório perguntam aqui se o comprador está junto dele.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Lab)
local BaseService = require(script.Parent.BaseService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local LabService = {}

local function monitorOf(base: Model?): BasePart?
	local computer = base and base:FindFirstChild("LabComputer")
	local monitor = computer and computer:FindFirstChild("Monitor")
	return if monitor and monitor:IsA("BasePart") then monitor else nil
end

local function isNear(player: Player): boolean
	local monitor = monitorOf(BaseService:GetBase(player))
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not monitor or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - monitor.Position).Magnitude <= Config.UseDistance
end

-- O jogador está junto do próprio computador? Se não, avisa na tela.
function LabService:Require(player: Player): boolean
	if isNear(player) then
		return true
	end
	NetServer.Send(player, "Toast", "Volte ao computador do seu laboratório.", "info")
	return false
end

local function setup(player: Player, base: Model)
	local monitor = monitorOf(base)
	if not monitor then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Usar"
	prompt.ObjectText = "Computador do Laboratório"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(who: Player)
		-- Só o dono usa o próprio computador.
		if who == player then
			NetServer.Send(player, "LabOpen")
		end
	end)
	CollectionService:AddTag(prompt, "OwnerPrompt")
	prompt.Parent = monitor

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(200, 36)
	gui.StudsOffset = Vector3.new(0, 3.5, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(0, 229, 255)
	label.TextStrokeTransparency = 0
	label.Text = "Laboratório"
	label.Parent = gui
	gui.Parent = monitor
end

function LabService:Init()
	BaseService.Built:Connect(setup)
end

return LabService
