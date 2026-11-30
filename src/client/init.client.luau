--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Util.Loader)

local controllers = Loader.LoadFolder(script.Controllers)
Loader.Run(controllers, "Client")
