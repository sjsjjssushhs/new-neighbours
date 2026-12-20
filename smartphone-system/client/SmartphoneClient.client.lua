-- New Neighbours: Smartphone client entry (LocalScript)
-- Wires the server remotes to the phone UI, apps and first-person view model,
-- and handles equipping/unequipping the Smartphone tool. R6 and R15 supported.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local function waitForChild(parent, name, timeout)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local result = nil
	local connection = parent.ChildAdded:Connect(function(child)
		if child.Name == name then
			result = child
		end
	end)
	local start = os.clock()
	while not result and os.clock() - start < timeout do
		task.wait(0.1)
	end
	connection:Disconnect()
	return result
end

local function requireModule(folder, name)
	local module = waitForChild(folder, name, 10)
	if not module then
		error("Smartphone: module '" .. name .. "' is missing from SmartphoneModules")
	end
	return require(module)
end

-- ---------------------------------------------------------------------------
-- Load modules
-- ---------------------------------------------------------------------------

local modulesFolder = waitForChild(script.Parent, "SmartphoneModules", 10)
if not modulesFolder then
	warn("Smartphone: SmartphoneModules folder is missing from StarterPlayerScripts")
	return
end

local Config = requireModule(modulesFolder, "Config")
local PhoneUI = requireModule(modulesFolder, "PhoneUI")
local ViewModel = requireModule(modulesFolder, "ViewModel")

local appsFolder = waitForChild(modulesFolder, "apps", 10)
if not appsFolder then
	warn("Smartphone: apps folder is missing from SmartphoneModules")
	return
end
local MessagesApp = requireModule(appsFolder, "MessagesApp")
local ContactsApp = requireModule(appsFolder, "ContactsApp")
local CallsApp = requireModule(appsFolder, "CallsApp")
local CameraApp = requireModule(appsFolder, "CameraApp")
local SettingsApp = requireModule(appsFolder, "SettingsApp")

-- ---------------------------------------------------------------------------
-- Wait for server remotes (created by SmartphoneServer at startup)
-- ---------------------------------------------------------------------------

local smartphoneFolder = waitForChild(ReplicatedStorage, "Smartphone", 15)
if not smartphoneFolder then
	warn("Smartphone: ReplicatedStorage.Smartphone was not created. Is SmartphoneServer.server.lua inside ServerScriptService?")
	return
end
local remotesFolder = waitForChild(smartphoneFolder, "Remotes", 5)
if not remotesFolder then
	warn("Smartphone: Remotes folder is missing")
	return
end

local remotes = {}
for _, name in ipairs({
	"GetPlayers",
	"GetMessages",
	"SendMessage",
	"NewMessage",
	"PlayerListChanged",
	"StartCall",
	"RespondCall",
	"EndCall",
	"CallState",
}) do
	local remote = waitForChild(remotesFolder, name, 5)
	if not remote then
		warn("Smartphone: remote '" .. name .. "' is missing")
		return
	end
	remotes[name] = remote
end

-- ---------------------------------------------------------------------------
-- Context shared with all apps
-- ---------------------------------------------------------------------------

local context = {
	Player = player,
	Config = Config,
	Players = {},
	Settings = {
		WallpaperIndex = Config.DefaultWallpaper,
		SoundEnabled = Config.DefaultSoundEnabled,
	},
	Remotes = remotes,
}

function context.SendMessage(targetUserId, body)
	remotes.SendMessage:FireServer(targetUserId, body)
end

function context.StartCall(targetUserId)
	remotes.StartCall:FireServer(targetUserId)
end

function context.RespondCall(callId, accept)
	remotes.RespondCall:FireServer(callId, accept)
end

function context.EndCall(callId)
	remotes.EndCall:FireServer(callId)
end

function context.PlayNotificationSound()
	if not context.Settings.SoundEnabled then
		return
	end
	if Config.NotificationSoundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = Config.NotificationSoundId
	sound.Volume = 0.6
	sound.Parent = Workspace
	sound:Play()
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- UI and view model
-- ---------------------------------------------------------------------------

local ui = PhoneUI.new(player, context, { MessagesApp, ContactsApp, CallsApp, CameraApp, SettingsApp })
local viewModel = ViewModel.new(player)

local currentTool = nil
local holdTrack = nil

local function playHoldAnimation()
	local character = player.Character
	if not character then
		return nil
	end
	local isR15 = character:FindFirstChild("RightHand") ~= nil
	local animationId = isR15 and Config.HoldAnimationIdR15 or Config.HoldAnimationIdR6
	if not animationId or animationId == 0 then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. tostring(animationId)
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if ok and track then
		track:Play()
		return track
	end
	return nil
end

local function onEquip(tool)
	currentTool = tool
	viewModel:Show(tool)
	holdTrack = playHoldAnimation()
	task.delay(0.3, function()
		if currentTool == tool then
			ui:Open()
			viewModel:SetHidden(true)
		end
	end)
end

local function onUnequip(tool)
	if currentTool == tool then
		currentTool = nil
	end
	if holdTrack then
		holdTrack:Stop()
		holdTrack = nil
	end
	ui:Close()
	viewModel:SetHidden(false)
	viewModel:Hide()
end

ui.OnCloseRequested = function()
	if currentTool then
		local tool = currentTool
		currentTool = nil
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack then
			tool.Parent = backpack
		end
		onUnequip(tool)
	else
		ui:Close()
	end
end

local function hookTool(tool)
	if tool.Name ~= "Smartphone" then
		return
	end
	tool.Equipped:Connect(function()
		onEquip(tool)
	end)
	tool.Unequipped:Connect(function()
		onUnequip(tool)
	end)
end

local function onCharacterAdded(character)
	currentTool = nil
	if holdTrack then
		holdTrack:Stop()
		holdTrack = nil
	end
	ui:Close()
	viewModel:HideImmediate()
	for _, child in character:GetChildren() do
		if child:IsA("Tool") then
			hookTool(child)
		end
	end
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			hookTool(child)
		end
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

-- ---------------------------------------------------------------------------
-- Server events
-- ---------------------------------------------------------------------------

remotes.NewMessage.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then
		return
	end
	local handled = MessagesApp.OnMessage(payload, context, ui)
	if not handled then
		context.PlayNotificationSound()
		ui:ShowNotification({
			Title = payload.SenderName or "Unknown",
			Body = payload.Body or "",
			OnTap = function()
				ui:Open()
				ui:OpenApp("messages", { UserId = payload.ConversationWith })
			end,
		})
	end
end)

remotes.PlayerListChanged.OnClientEvent:Connect(function(list)
	if typeof(list) == "table" then
		ContactsApp.OnPlayerListChanged(list, context, ui)
	end
end)

remotes.CallState.OnClientEvent:Connect(function(payload)
	CallsApp.HandleCallState(payload, context, ui)
end)

-- Initial player list for contacts and message pickers.
task.spawn(function()
	local ok, list = pcall(function()
		return remotes.GetPlayers:InvokeServer()
	end)
	if ok and typeof(list) == "table" then
		context.Players = list
		ContactsApp.OnPlayerListChanged(list, context, ui)
	end
end)
