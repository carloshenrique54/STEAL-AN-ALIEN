--!strict
-- Puxão no cliente: barra de captura, cabo e os comandos do minigame do alien arpoado. Só envia
-- intenções (PullInput); quem simula e decide é o servidor. O desenho de cada minigame fica em
-- client/Minigames/Views.
-- No toque há botões em volta do pulo; no teclado e mouse: E ou clique, Q/E no Cabo de guerra
-- e 1/2/3 no Cadê ele?.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Cable = require(script.Parent.Parent.Effects.Cable)
local Views = require(script.Parent.Parent.Minigames.Views)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local AlienPose = require(script.Parent.Parent.State.AlienPose)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)

local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(20, 24, 36)
local GREEN = Color3.fromRGB(90, 230, 120)
local RED = Color3.fromRGB(255, 70, 70)
local HELD = Color3.fromRGB(255, 255, 255)
local FLASH_SECONDS = 0.2
local CHOICE_SIZE = 72

-- O que mantém um comando apertado: tecla, "mouse" ou o toque (InputObject).
type Source = any

type Session = {
	Kind: Views.Kind,
	View: Views.View,
	Root: Folder,
	Panel: Frame,
	Fill: Frame,
	Hint: TextLabel,
	Choices: Frame?,
	Buttons: { [number]: TextButton },
	Slots: { [number]: string },
	Held: { [number]: Source },
	Alien: BasePart,
	Cable: Cable.Cable?,
	Progress: number,
}

local KEYS: { [string]: { [Enum.KeyCode]: number } } = {
	hold = { [Enum.KeyCode.E] = 1 },
	tap = { [Enum.KeyCode.E] = 1 },
	sides = { [Enum.KeyCode.Q] = 2, [Enum.KeyCode.E] = 3 },
	choice = {
		[Enum.KeyCode.One] = 1,
		[Enum.KeyCode.Two] = 2,
		[Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.KeypadOne] = 1,
		[Enum.KeyCode.KeypadTwo] = 2,
		[Enum.KeyCode.KeypadThree] = 3,
	},
}

local MinigameController = {}

local function round(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2): Frame
	local new = Instance.new("Frame")
	new.Name = name
	new.Position = position
	new.Size = size
	new.BackgroundTransparency = 1
	new.BorderSizePixel = 0
	new.Parent = parent
	return new
end

local function label(parent: Instance, name: string, content: string, y: number, height: number): TextLabel
	local new = Instance.new("TextLabel")
	new.Name = name
	new.Position = UDim2.fromOffset(0, y)
	new.Size = UDim2.new(1, 0, 0, height)
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextScaled = true
	new.TextColor3 = Color3.new(1, 1, 1)
	new.TextStrokeTransparency = 0.2
	new.Text = content
	new.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = height - 2
	limit.Parent = new
	return new
end

local function button(parent: Instance, name: string, content: string, color: Color3): TextButton
	local new = Instance.new("TextButton")
	new.Name = name
	new.BackgroundColor3 = color
	new.AutoButtonColor = false
	new.Font = Enum.Font.FredokaOne
	new.TextSize = 24
	new.TextColor3 = Color3.new(1, 1, 1)
	new.TextStrokeTransparency = 0.4
	new.Text = content
	new.Parent = parent
	return new
end

function MinigameController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MinigameHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 2
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local session: Session? = nil
	local touch = false
	local slots: any = nil

	-- Ajusta tudo à tela e ao jeito de jogar (também no meio de um puxão).
	local function layout()
		local current = session
		if not current then
			return
		end
		local panel = current.Panel
		local choices = current.Choices
		if touch then
			-- No topo, longe dos polegares, entre a coluna da esquerda e o quadro da Gosma.
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.new(0.5, 0, 0, 14)
			panel.Size = UDim2.new(1, -430, 0, 90)
		else
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Position = UDim2.new(0.5, 0, 1, if choices then -(CHOICE_SIZE + 24) else -24)
			panel.Size = UDim2.fromOffset(320, 108)
		end
		current.Hint.Visible = not touch
		for code, control in current.Buttons do
			control.Visible = touch
			if slots then
				local slot = slots[current.Slots[code]]
				control.Position = TouchSlots.Position(slot)
				control.Size = TouchSlots.Size(slot)
			end
		end
	end

	InputMode.Observe(function(value)
		touch = value
		layout()
	end)
	TouchSlots.Observe(function(value)
		slots = value
		layout()
	end)

	local function paint(current: Session)
		for code, control in current.Buttons do
			control.BackgroundColor3 = if current.Held[code] then HELD else CYAN
			control.TextColor3 = if current.Held[code] then PANEL else Color3.new(1, 1, 1)
		end
	end

	local function press(code: number, source: Source)
		local current = session
		if not current then
			return
		end
		local mode = current.Kind.Mode
		if mode == "choice" then
			NetClient.Send("PullInput", code)
			return
		end
		if current.Held[code] then
			return
		end
		current.Held[code] = source
		NetClient.Send("PullInput", code)
		paint(current)
	end

	local function release(matches: (source: Source) -> boolean)
		local current = session
		if not current then
			return
		end
		for code, source in current.Held do
			if not matches(source) then
				continue
			end
			current.Held[code] = nil
			-- Nos toques soltar não é um comando; segurando, volta ao outro lado se houver.
			if current.Kind.Mode ~= "tap" then
				local other = next(current.Held)
				NetClient.Send("PullInput", other or 0)
			end
		end
		paint(current)
	end

	local function pressedBy(control: GuiButton, code: number)
		control.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				press(code, input)
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				press(code, "mouse")
			end
		end)
	end

	local function stop()
		local current = session
		if not current then
			return
		end
		session = nil
		AlienPose.Set(current.Alien, nil)
		if current.Cable then
			current.Cable:Destroy()
		end
		current.Root:Destroy()
		PullState.Set(false)
	end

	local function start(alien: BasePart, kind: Views.Kind, setup: any, state: any)
		stop()
		local root = Instance.new("Folder")
		root.Name = "Pull"
		root.Parent = gui

		local panel = frame(root, "Panel", UDim2.new(), UDim2.new())
		local limit = Instance.new("UISizeConstraint")
		limit.MinSize = Vector2.new(220, 0)
		limit.MaxSize = Vector2.new(320, math.huge)
		limit.Parent = panel

		local bar = frame(panel, "PullBar", UDim2.new(), UDim2.new(1, 0, 0, 22))
		bar.BackgroundTransparency = 0
		bar.BackgroundColor3 = PANEL
		round(bar, UDim.new(0.5, 0))
		local fill = frame(bar, "Fill", UDim2.new(), UDim2.fromScale(0, 1))
		fill.BackgroundTransparency = 0
		fill.BackgroundColor3 = CYAN
		round(fill, UDim.new(0.5, 0))
		label(panel, "Title", kind.Title, 26, 18)
		local indicator = frame(panel, "Indicator", UDim2.fromOffset(0, 50), UDim2.new(1, 0, 0, 36))
		local hint = label(panel, "KeyHint", kind.KeyHint, 90, 16)

		local buttons: { [number]: TextButton } = {}
		local buttonSlots: { [number]: string } = {}
		local function actionButton(code: number, name: string, content: string, slot: string)
			local control = button(root, name, content, CYAN)
			control.AnchorPoint = Vector2.new(1, 1)
			round(control, UDim.new(0.5, 0))
			pressedBy(control, code)
			buttons[code] = control
			buttonSlots[code] = slot
		end

		local choiceRow: Frame? = nil
		local choices: { TextButton } = {}
		if kind.Mode == "sides" then
			actionButton(2, "PullLeftButton", "◀", "PullLeft")
			actionButton(3, "PullRightButton", "▶", "PullRight")
		elseif kind.Mode == "choice" then
			local row = frame(
				root,
				"Choices",
				UDim2.new(0.5, 0, 1, -16),
				UDim2.fromOffset(CHOICE_SIZE * 3 + 20, CHOICE_SIZE)
			)
			row.AnchorPoint = Vector2.new(0.5, 1)
			for index = 1, 3 do
				local choice = button(row, `Choice{index}`, tostring(index), PANEL)
				choice.Position = UDim2.fromOffset((index - 1) * (CHOICE_SIZE + 10), 0)
				choice.Size = UDim2.fromOffset(CHOICE_SIZE, CHOICE_SIZE)
				round(choice, UDim.new(0, 14))
				pressedBy(choice, index)
				choices[index] = choice
			end
			choiceRow = row
		else
			actionButton(1, "PullButton", "PUXAR", "Pull")
		end

		local character = Players.LocalPlayer.Character
		local humanoidRoot = character and character:FindFirstChild("HumanoidRootPart")
		local cable = if humanoidRoot and humanoidRoot:IsA("BasePart")
			then Cable.new(humanoidRoot, alien)
			else nil

		local held: { [number]: Source } = {}
		local view = kind.Create({
			Setup = setup,
			State = state,
			Indicator = indicator,
			Alien = alien,
			Choices = choices,
			Held = function(code)
				return held[code] ~= nil
			end,
			SetJerking = function(jerking)
				if cable then
					cable:SetJerking(jerking)
				end
			end,
			Flash = function(good)
				fill.BackgroundColor3 = if good then GREEN else RED
				bar.BackgroundColor3 = if good then PANEL else RED
				task.delay(FLASH_SECONDS, function()
					fill.BackgroundColor3 = CYAN
					bar.BackgroundColor3 = PANEL
				end)
			end,
		})

		session = {
			Kind = kind,
			View = view,
			Root = root,
			Panel = panel,
			Fill = fill,
			Hint = hint,
			Choices = choiceRow,
			Buttons = buttons,
			Slots = buttonSlots,
			Held = held,
			Alien = alien,
			Cable = cable,
			Progress = 0,
		}
		layout()
		PullState.Set(true)
	end

	NetClient.On("PullStarted", function(alien: any, behavior: any, setup: any, state: any)
		local kind = if type(behavior) == "string" then Views[behavior] else nil
		if typeof(alien) ~= "Instance" or not alien:IsA("BasePart") or not kind then
			return
		end
		if type(setup) == "table" and type(state) == "table" then
			start(alien, kind, setup, state)
		end
	end)

	NetClient.On("PullProgress", function(progress: any, state: any)
		local current = session
		if current and type(progress) == "number" and type(state) == "table" then
			current.Progress = progress
			current.View.OnState(state)
		end
	end)

	NetClient.On("PullEnded", stop)

	UserInputService.InputBegan:Connect(function(input, processed)
		local current = session
		if processed or not current then
			return
		end
		local code = KEYS[current.Kind.Mode][input.KeyCode]
		if code then
			press(code, input.KeyCode)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			-- O toque fica de fora: arrastar o dedo é para girar a câmera.
			if current.Kind.Mode == "hold" or current.Kind.Mode == "tap" then
				press(1, "mouse")
			end
		end
	end)

	-- Soltar em qualquer lugar da tela vale.
	UserInputService.InputEnded:Connect(function(input)
		release(function(source)
			if source == "mouse" then
				return input.UserInputType == Enum.UserInputType.MouseButton1
			end
			return source == input or source == input.KeyCode
		end)
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local current = session
		if not current then
			return
		end
		local shown = current.Fill.Size.X.Scale
		current.Fill.Size = UDim2.fromScale(shown + (current.Progress - shown) * math.min(1, dt * 15), 1)
		current.View.Step(Workspace:GetServerTimeNow(), dt)
		if current.Cable then
			current.Cable:Step(os.clock())
		end
	end)
end

return MinigameController
