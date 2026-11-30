--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Util.Loader)

local services = Loader.LoadFolder(script.Services)
Loader.Run(services, "Server")
