--!strict
-- Fala de um alien numa caixa em cima dele: as letras aparecem uma a uma, com som de teclado. Uma
-- fala nova troca a anterior; a caixa some no fim do tempo, ou quando o alien é arpoado ou vai
-- embora.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Audio = require(script.Parent.Parent.State.Audio)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

-- "Apple Keyboard 91" e "49" (Pro Sound Effects, Creator Store): uma tecla macia.
local KEY_IDS = { 9113146615, 9113144154 }
local LETTERS_PER_SECOND = 18
-- Uma tecla a cada tantas letras, para não embolar.
local LETTERS_PER_KEY = 2
-- Teclas tocando ao mesmo tempo (cada uma dura menos de meio segundo).
local VOICES = 5
local KEY_VOLUME = 0.55
local WIDTH = 310
local HEIGHT = 84
local MAX_DISTANCE = 70

local SpeechBox = {}

local current: { [BasePart]: () -> () } = {}
setmetatable(current :: any, { __mode = "k" })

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

	local letters: { string } = {}
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end

	local keys: { Sound } = {}
	for index = 1, VOICES do
		local key = Instance.new("Sound")
		key.SoundId = `rbxassetid://{KEY_IDS[(index - 1) % #KEY_IDS + 1]}`
		key.Volume = KEY_VOLUME
		-- Perto da câmera da cutscene o volume é cheio.
		key.RollOffMinDistance = 20
		key.RollOffMaxDistance = MAX_DISTANCE
		Audio.Add(key)
		key.Parent = holder
		table.insert(keys, key)
	end

	if not Accessibility.ReducedMotion() then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.5
		scale.Parent = box
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	local started = os.clock()
	local shown = 0
	local typed = 0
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
		local count = math.min(math.floor(time * LETTERS_PER_SECOND) + 1, #letters)
		if count > shown then
			shown = count
			label.MaxVisibleGraphemes = count
			if letters[count] ~= " " then
				if typed % LETTERS_PER_KEY == 0 then
					local key = keys[(typed // LETTERS_PER_KEY) % #keys + 1]
					key.PlaybackSpeed = pitch * (0.92 + math.random() * 0.16)
					key:Play()
				end
				typed += 1
			end
		end
	end)
	current[alien] = close
end

return SpeechBox
