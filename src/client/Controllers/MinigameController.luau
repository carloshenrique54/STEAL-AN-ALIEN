--!strict
-- Puxão no cliente: quadro da captura (nome e raridade, minigame, barra), cabo, palavras de
-- acerto e erro, cartaz do resultado e os comandos do minigame do alien arpoado. Só envia
-- intenções (PullInput); quem simula e decide é o servidor. O desenho de cada minigame fica em
-- client/Minigames/Views.
-- No toque há botões em volta do pulo; no teclado e mouse: E ou clique, Q/E no Cabo de guerra
-- e 1/2/3 no Cadê ele?.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)

local Cable = require(script.Parent.Parent.Effects.Cable)
local Views = require(script.Parent.Parent.Minigames.Views)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local AlienPose = require(script.Parent.Parent.State.AlienPose)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(20, 24, 36)
local TRACK = Color3.fromRGB(10, 13, 22)
local GREEN = Color3.fromRGB(90, 230, 120)
local YELLOW = Color3.fromRGB(255, 205, 40)
local RED = Color3.fromRGB(255, 70, 70)
local FLASH_SECONDS = 0.2
local WORD_SECONDS = 0.7
local RESULT_SECONDS = 1.8
local GO_SECONDS = 0.4
local CHOICE_SIZE = 72
local INDICATOR_HEIGHT = 48
-- Altura do quadro: no toque não há a linha das teclas.
local PANEL_HEIGHT = 130
local PANEL_HEIGHT_TOUCH = 112

-- O que mantém um comando apertado: tecla, "mouse" ou o toque (InputObject).
type Source = any

type Session = {
	Kind: Views.Kind,
	View: Views.View,
	Root: Folder,
	Panel: Frame,
	Fill: Frame,
	Bar: Frame,
	Hint: TextLabel,
	Overlay: TextLabel,
	StartsAt: number,
	FlashUntil: number,
	FlashGood: boolean,
	Choices: Frame?,
	Buttons: { [number]: TextButton },
	Actions: { [number]: Kit.Button },
	Slots: { [number]: string },
	Held: { [number]: Source },
	Alien: BasePart,
	Cable: Cable.Cable?,
	Progress: number,
	-- Para o cartaz do resultado (o alien some quando é capturado).
	Name: string,
	Color: Color3,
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

-- Vermelho no começo, amarelo no meio, verde quase lá.
local function progressColor(progress: number): Color3
	if progress < 0.5 then
		return RED:Lerp(YELLOW, progress * 2)
	end
	return YELLOW:Lerp(GREEN, (progress - 0.5) * 2)
end

local function outline(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

-- Texto grande que nasce pequeno, fica um instante e some (acerto, erro, resultado).
local function popup(
	parent: Instance,
	content: string,
	color: Color3,
	position: UDim2,
	size: number,
	seconds: number
)
	local new = Instance.new("TextLabel")
	new.Name = "Popup"
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.Position = position
	new.Size = UDim2.fromOffset(420, size * 3)
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextSize = size
	new.TextColor3 = color
	new.TextStrokeTransparency = 0
	new.RichText = true
	new.Text = content
	new.Parent = parent
	if not Accessibility.ReducedMotion() then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.4
		scale.Parent = new
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	task.delay(seconds, function()
		if new.Parent then
			TweenService
				:Create(new, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
			task.wait(0.3)
			new:Destroy()
		end
	end)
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
			-- No topo, longe dos polegares (os menus somem no puxão).
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.new(0.5, 0, 0, 8)
			panel.Size = UDim2.new(1, -430, 0, PANEL_HEIGHT_TOUCH)
		else
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Position = UDim2.new(0.5, 0, 1, if choices then -(CHOICE_SIZE + 24) else -16)
			panel.Size = UDim2.fromOffset(440, PANEL_HEIGHT)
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
		for code, action in current.Actions do
			local held = current.Held[code] ~= nil
			action.Face.BackgroundColor3 = if held then Theme.Colors.Light else Theme.Colors.Accent
			action.SetPressed(held)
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
		current.Alien:SetAttribute("Noise", nil)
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

		local speciesId = alien:GetAttribute("Species")
		local species = Species.ById[if type(speciesId) == "string" then speciesId else ""]
		local rarity = if species then Rarities.ById[species.Rarity] else nil
		local rarityColor = if rarity then Color3.fromHex(rarity.Color) else CYAN
		local alienName = if species then species.DisplayName else "Alien"
		local rarityName = if rarity then rarity.DisplayName else ""

		local panel = frame(root, "Panel", UDim2.new(), UDim2.new())
		Accessibility.Backing(panel, 0.08)
		panel.BackgroundColor3 = PANEL
		round(panel, UDim.new(0, 14))
		outline(panel, rarityColor, 2)
		local limit = Instance.new("UISizeConstraint")
		limit.MinSize = Vector2.new(250, 0)
		limit.MaxSize = Vector2.new(440, math.huge)
		limit.Parent = panel
		local inner = frame(panel, "Inner", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0))

		local nameLabel = label(inner, "AlienName", alienName, 5, 18)
		nameLabel.TextColor3 = rarityColor
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.Size = UDim2.new(0.65, 0, 0, 18)
		local tag = label(inner, "Rarity", Format.Upper(rarityName), 6, 16)
		tag.TextColor3 = rarityColor
		tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.Position = UDim2.new(0.65, 0, 0, 6)
		tag.Size = UDim2.new(0.35, 0, 0, 16)
		label(inner, "Title", kind.Title, 25, 16)

		local indicator =
			frame(inner, "Indicator", UDim2.fromOffset(0, 45), UDim2.new(1, 0, 0, INDICATOR_HEIGHT))
		local overlay = label(inner, "Ready", "PREPARE-SE!", 45, INDICATOR_HEIGHT)
		overlay.ZIndex = 5
		overlay.BackgroundColor3 = TRACK
		Accessibility.Backing(overlay, 0.15)
		overlay.TextColor3 = YELLOW
		round(overlay, UDim.new(0, 8))
		local overlayLimit = overlay:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
		overlayLimit.MaxTextSize = 26

		local bar = frame(inner, "PullBar", UDim2.fromOffset(0, 97), UDim2.new(1, 0, 0, 10))
		bar.BackgroundTransparency = 0
		bar.BackgroundColor3 = TRACK
		round(bar, UDim.new(0.5, 0))
		local fill = frame(bar, "Fill", UDim2.new(), UDim2.fromScale(0, 1))
		fill.BackgroundTransparency = 0
		fill.BackgroundColor3 = RED
		round(fill, UDim.new(0.5, 0))
		local hint = label(inner, "KeyHint", kind.KeyHint, 111, 15)
		hint.TextColor3 = Color3.fromRGB(180, 190, 210)

		local buttons: { [number]: TextButton } = {}
		local actions: { [number]: Kit.Button } = {}
		local buttonSlots: { [number]: string } = {}
		-- `content` é o texto do botão; `icon`, o desenho que o substitui.
		local function actionButton(code: number, name: string, content: string, icon: string?, slot: string)
			local action = Kit.Button(root, name, Theme.Colors.Accent, Theme.Radius.Round)
			action.Root.AnchorPoint = Vector2.new(1, 1)
			if icon then
				local drawing = Icons.new(action.Face, icon, UDim2.fromScale(0.55, 0.55))
				drawing.AnchorPoint = Vector2.new(0.5, 0.5)
				drawing.Position = UDim2.fromScale(0.5, 0.5)
			else
				local words =
					Kit.Label(action.Face, "Label", content, Theme.TextSize.Title, Theme.Colors.Text)
				words.Size = UDim2.fromScale(1, 1)
			end
			pressedBy(action.Root, code)
			buttons[code] = action.Root
			actions[code] = action
			buttonSlots[code] = slot
		end

		local choiceRow: Frame? = nil
		local choices: { TextButton } = {}
		if kind.Mode == "sides" then
			actionButton(2, "PullLeftButton", "", "Left", "PullLeft")
			actionButton(3, "PullRightButton", "", "Right", "PullRight")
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
			actionButton(1, "PullButton", "PUXAR", nil, "Pull")
		end

		local character = Players.LocalPlayer.Character
		local humanoidRoot = character and character:FindFirstChild("HumanoidRootPart")
		-- O cabo sai do bocal da ferramenta na mão; sem ela, do corpo.
		local tool = character and character:FindFirstChild(Gear.ToolName)
		local muzzle = tool and tool:FindFirstChild(Gear.MuzzleName)
		local source = if muzzle and muzzle:IsA("BasePart") then muzzle else humanoidRoot
		local toolId = Players.LocalPlayer:GetAttribute("GearTool")
		local cable = if source and source:IsA("BasePart")
			then Cable.new(source, alien, if type(toolId) == "string" then toolId else nil)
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
			Flash = function(good, word)
				local current = session
				if current then
					current.FlashGood = good
					current.FlashUntil = os.clock() + FLASH_SECONDS
				end
				if word then
					local y = if touch
						then UDim2.new(0.5, 0, 0, PANEL_HEIGHT_TOUCH + 34)
						else UDim2.new(
							0.5,
							0,
							1,
							-(PANEL_HEIGHT + if choiceRow then CHOICE_SIZE + 60 else 50)
						)
					popup(gui, word, if good then GREEN else RED, y, 28, WORD_SECONDS)
				end
			end,
		})

		session = {
			Kind = kind,
			View = view,
			Root = root,
			Panel = panel,
			Fill = fill,
			Bar = bar,
			Hint = hint,
			Overlay = overlay,
			StartsAt = if type(setup.StartedAt) == "number" then setup.StartedAt else 0,
			FlashUntil = 0,
			FlashGood = false,
			Name = alienName,
			Color = rarityColor,
			Choices = choiceRow,
			Buttons = buttons,
			Actions = actions,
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

	NetClient.On("PullEnded", function(result: any, perfect: any, bonus: any)
		local current = session
		if current then
			local headline, color = "ESCAPOU!", RED
			if result == "Captured" then
				headline, color = "CAPTURADO!", GREEN
				if perfect == true then
					headline, color = "CAPTURA PERFEITA!", YELLOW
				end
			elseif result == "Broken" then
				headline = "O CABO ARREBENTOU!"
			end
			local detail = `<font color="#{current.Color:ToHex()}">{current.Name}</font>`
			if type(bonus) == "number" and bonus > 0 then
				detail ..= `  +{Format.Number(bonus)} Gosma`
			end
			popup(
				gui,
				`{headline}\n<font size="20">{detail}</font>`,
				color,
				UDim2.fromScale(0.5, 0.3),
				34,
				RESULT_SECONDS
			)
		end
		stop()
	end)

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
		shown += (current.Progress - shown) * math.min(1, dt * 15)
		current.Fill.Size = UDim2.fromScale(shown, 1)
		local flashing = os.clock() < current.FlashUntil
		current.Fill.BackgroundColor3 = if flashing
			then (if current.FlashGood then GREEN else RED)
			else progressColor(shown)
		current.Bar.BackgroundColor3 = if flashing and not current.FlashGood then RED else TRACK

		local now = Workspace:GetServerTimeNow()
		current.Overlay.Visible = now < current.StartsAt + GO_SECONDS
		if now >= current.StartsAt then
			current.Overlay.Text = "VAI!"
			current.Overlay.TextColor3 = GREEN
			current.Overlay.BackgroundTransparency = 1
		end
		current.View.Step(now, dt)
		if current.Cable then
			current.Cable:Step(os.clock())
		end
	end)
end

return MinigameController
