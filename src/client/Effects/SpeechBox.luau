--!strict
-- Fala de um alien numa caixa em cima dele: as letras aparecem uma a uma, com som de teclado. Uma
-- fala nova troca a anterior; a caixa some no fim do tempo, ou quando o alien é arpoado ou vai
-- embora.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)
local Typing = require(script.Parent.Typing)
local InstanceMemory = require(game:GetService("ReplicatedStorage").Shared.Util.InstanceMemory)

local WIDTH = 310
local HEIGHT = 84
local MAX_DISTANCE = 70

local SpeechBox = {}

local current: { [BasePart]: () -> () } = {}

local function build(position: Vector3, text: string): (BasePart, TextLabel, Frame)
	local holder = Instance.new("Part")
	holder.Name = "Speech"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	-- A caixa cresce para cima do ponto.
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.MaxDistance = MAX_DISTANCE

	local box = Kit.Panel(gui, "Box", Theme.Colors.Text, Theme.Radius.Small)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.new(1, -12, 1, -12)
	local border = box:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color = Theme.Colors.Light
	end

	local label = Kit.Label(box, "Line", text, Theme.TextSize.Title + 2, Theme.Colors.Light)
	label.Position = UDim2.fromOffset(8, 4)
	label.Size = UDim2.new(1, -16, 1, -8)
	label.TextWrapped = true
	label.MaxVisibleGraphemes = 0

	gui.Parent = holder
	holder.Parent = Workspace
	return holder, label, box
end

-- `pitch` é o tom da voz de quem fala.
function SpeechBox.Say(alien: BasePart, position: Vector3, text: string, seconds: number, pitch: number)
	local previous = current[alien]
	if previous then
		previous()
	end
	local spot = alien.Parent
	local holder, label, box = build(position, text)

	local letters = Typing.Letters(text)
	local press = Typing.Keys(holder, MAX_DISTANCE)

	if not Accessibility.ReducedMotion() then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.5
		scale.Parent = box
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	local started = os.clock()
	local shown = 0
	local connection: RBXScriptConnection
	local function close()
		connection:Disconnect()
		holder:Destroy()
		current[alien] = nil
	end
	connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - started
		if time >= seconds or alien.Parent ~= spot or alien:GetAttribute("ClaimedAt") ~= nil then
			close()
			return
		end
		local count = math.min(math.floor(time * Typing.LettersPerSecond) + 1, #letters)
		while shown < count do
			shown += 1
			label.MaxVisibleGraphemes = shown
			press(letters[shown], pitch)
		end
	end)
	current[alien] = close
	InstanceMemory.Watch(current, alien)
end

return SpeechBox
