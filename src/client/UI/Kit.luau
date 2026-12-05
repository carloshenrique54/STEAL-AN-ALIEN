--!strict
-- Peças da HUD no tema (Theme): cantos, contornos, placas, textos e o botão "de brinquedo".

local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local Kit = {}

export type Button = {
	-- Área de toque: posição, tamanho, visibilidade e Activated são dela.
	Root: TextButton,
	-- A parte colorida que afunda; ícones e textos vão aqui dentro.
	Face: Frame,
	-- Para quem aperta por tecla: mantém a face afundada.
	SetPressed: (pressed: boolean) -> (),
}

function Kit.Corner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

-- Contorno preto em volta da peça (o traço cresce para fora dela).
function Kit.Outline(parent: Instance, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Line
	stroke.Thickness = thickness or Theme.Stroke.Thick
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Kit.Panel(parent: Instance, name: string, color: Color3, radius: UDim): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = color
	panel.BorderSizePixel = 0
	Kit.Corner(panel, radius)
	Kit.Outline(panel)
	panel.Parent = parent
	return panel
end

function Kit.Label(parent: Instance, name: string, content: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = content
	label.Parent = parent
	return label
end

-- Contorno preto nas letras, para o texto claro ler sobre qualquer cor.
function Kit.Inked(label: TextLabel)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Line
	stroke.Thickness = Theme.Stroke.Thin
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	label.TextColor3 = Colors.Light
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

function Kit.Button(parent: Instance, name: string, color: Color3, radius: UDim): Button
	local root = Instance.new("TextButton")
	root.Name = name
	root.BackgroundTransparency = 1
	root.AutoButtonColor = false
	root.Text = ""

	-- Face e lábio ficam recuados pelo traço: o desenho inteiro cabe na área de toque.
	local inset = Theme.Stroke.Thick
	local size = UDim2.new(1, -inset * 2, 1, -inset * 2 - Theme.Lip)
	local up = UDim2.fromOffset(inset, inset)
	local down = UDim2.fromOffset(inset, inset + Theme.Lip - 1)

	local lip = Kit.Panel(root, "Lip", Colors.Line, radius)
	lip.Position = UDim2.fromOffset(inset, inset + Theme.Lip)
	lip.Size = size

	local face = Kit.Panel(root, "Face", color, radius)
	face.Position = up
	face.Size = size
	face.ZIndex = 2

	local function setPressed(pressed: boolean)
		face.Position = if pressed then down else up
	end

	root.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		setPressed(true)
		-- O dedo pode sair do botão antes de levantar: acompanha o próprio toque.
		local watch: RBXScriptConnection
		watch = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				watch:Disconnect()
				setPressed(false)
			end
		end)
	end)
	root.InputEnded:Connect(function(input)
		if isPress(input) then
			setPressed(false)
		end
	end)
	root.MouseLeave:Connect(function()
		setPressed(false)
	end)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		setPressed(false)
	end)

	root.Parent = parent
	return { Root = root, Face = face, SetPressed = setPressed }
end

return Kit
