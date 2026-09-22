local BookSystemClient = require(script:WaitForChild("BookSystemClient"))
local WindController = require(script:WaitForChild("WindController"))
local CameraToggle = require(script:WaitForChild("CameraToggle"))
local NPCTeleportClient = require(script:WaitForChild("NPCTeleportClient"))

BookSystemClient.Start()
WindController.Start()
CameraToggle.Start()
NPCTeleportClient.Start()
