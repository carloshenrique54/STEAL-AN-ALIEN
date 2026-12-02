--!strict
-- Mostra no chat as mensagens que o servidor manda ao jogador (hoje: respostas dos comandos de debug).

local TextChatService = game:GetService("TextChatService")

local NetClient = require(script.Parent.Parent.Net.NetClient)

local ChatFeedbackController = {}

function ChatFeedbackController:Start()
	NetClient.On("DebugMessage", function(text: any)
		if type(text) ~= "string" then
			return
		end
		local channel = TextChatService:WaitForChild("TextChannels"):FindFirstChild("RBXSystem")
		if channel and channel:IsA("TextChannel") then
			channel:DisplaySystemMessage(text)
		else
			print(`[Servidor] {text}`)
		end
	end)
end

return ChatFeedbackController
