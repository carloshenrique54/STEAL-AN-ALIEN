--!strict
-- Serviço de verificação da Etapa 0: confirma que o Rojo sincronizou o servidor.
-- Remover na Etapa 1.

local HelloService = {}

function HelloService:Start()
	print("[STEAL AN ALIEN] servidor iniciado via Rojo")
end

return HelloService
