--!strict
-- UserIds com acesso aos comandos de debug fora do Studio (servidores publicados).
-- No Studio os comandos funcionam para qualquer jogador.

return table.freeze({
	AdminUserIds = table.freeze({} :: { number }),
})
