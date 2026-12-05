--!strict
-- Peças do menu, da abertura e dos balões do tutorial: cantos, textos e botões no visual escuro.
-- As janelas do jogo usam `Window` e o tema.

local Widgets = {}

Widgets.Colors = table.freeze({
	Cyan = Color3.fromRGB(0, 229, 255),
	Yellow = Color3.fromRGB(255, 205, 40),
	Orange = Color3.fromRGB(255, 140, 0),
	Green = Color3.fromRGB(150, 255, 90),
	Red = Color3.fromRGB(255, 90, 90),
	Panel = Color3.fromRGB(20, 24, 36),
	Muted = Color3.fromRGB(180, 190, 210),
	Disabled = Color3.fromRGB(110, 116, 132),
})

local Colors = Widgets.Colors
local CONFIRM_SECONDS = 3

function Widgets.Round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Widgets.Label(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local new = Instance.new("TextLabel")
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextSize = size
	new.TextColor3 = color
	new.TextXAlignment = Enum.TextXAlignment.Left
	new.TextTruncate = Enum.TextTruncate.AtEnd
	new.Text = content
	new.Parent = parent
	return new
end

-- Texto que encolhe para caber numa linha estreita.
function Widgets.FitLabel(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local new = Widgets.Label(parent, content, size, color)
	new.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = new
	return new
end

function Widgets.Button(parent: Instance, name: string, content: string, color: Color3): TextButton
	local new = Instance.new("TextButton")
	new.Name = name
	new.BackgroundColor3 = color
	new.Font = Enum.Font.FredokaOne
	new.TextSize = 14
	new.TextColor3 = Colors.Panel
	new.Text = content
	new.Parent = parent
	Widgets.Round(new, 8)
	return new
end

-- Só executa no segundo toque, dado em até CONFIRM_SECONDS.
function Widgets.Confirmed(control: TextButton, action: () -> ())
	local armed = 0
	local text, color = control.Text, control.BackgroundColor3
	control.Activated:Connect(function()
		if os.clock() < armed then
			armed = 0
			control.Text, control.BackgroundColor3 = text, color
			action()
			return
		end
		local until_ = os.clock() + CONFIRM_SECONDS
		armed = until_
		control.Text, control.BackgroundColor3 = "CONFIRMA?", Colors.Red
		task.delay(CONFIRM_SECONDS, function()
			if armed == until_ and control.Parent then
				control.Text, control.BackgroundColor3 = text, color
			end
		end)
	end)
end

return Widgets
