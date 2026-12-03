--!strict
-- Como o jogador está jogando. Botões de toque na tela só aparecem para quem não está no
-- teclado e mouse (celular, tablet e, por não ter atalhos próprios, controle).

local UserInputService = game:GetService("UserInputService")

local InputMode = {}

function InputMode.UsesTouchButtons(): boolean
	return UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
end

-- Chama agora e sempre que o jogador trocar (ex.: tablet que ganha um teclado).
function InputMode.Observe(callback: (touchButtons: boolean) -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		callback(InputMode.UsesTouchButtons())
	end)
	callback(InputMode.UsesTouchButtons())
end

return InputMode
