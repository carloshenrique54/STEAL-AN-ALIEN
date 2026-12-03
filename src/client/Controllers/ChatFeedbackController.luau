--!strict
-- Mostra no chat as mensagens que o servidor manda ao jogador:
-- respostas dos comandos de debug (DebugMessage) e avisos da caçada (Notice).

local TextChatService = game:GetService("TextChatService")

local NetClient = require(script.Parent.Parent.Net.NetClient)

local ChatFeedbackController = {}

local function show(text: any)
	if type(text) ~= "string" then
		return
	end
	local channel = TextChatService:WaitForChild("TextChannels"):FindFirstChild("RBXSystem")
	if channel and channel:IsA("TextChannel") then
		channel:DisplaySystemMessage(text)
	else
		print(`[Servidor] {text}`)
	end
end

-- Aviso que nasce no próprio aparelho (sem passar pelo servidor).
function ChatFeedbackController.Show(text: string)
	show(text)
end

function ChatFeedbackController:Start()
	NetClient.On("DebugMessage", show)
	NetClient.On("Notice", show)
end

return ChatFeedbackController
