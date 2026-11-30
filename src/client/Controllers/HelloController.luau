--!strict
-- Controller de verificação da Etapa 0: confirma que o Rojo sincronizou o cliente.
-- Remover na Etapa 1.

local HelloController = {}

function HelloController:Start()
	print("[STEAL AN ALIEN] cliente iniciado via Rojo")
end

return HelloController
