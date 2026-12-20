-- New Neighbours: Smartphone server
-- Owns all RemoteEvents/RemoteFunctions, validates every request, stores
-- in-memory message history and manages simulated calls.
-- Clients can only message/call players in the same server and can only read
-- conversations they are a participant of. No economy or private-data remotes exist.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Keep in sync with Config.module.lua (MaxMessageLength).
local MAX_MESSAGE_LENGTH = 280
local MESSAGE_COOLDOWN = 0.4 -- seconds between messages per player
local MESSAGE_WINDOW = 10 -- seconds
local MESSAGE_WINDOW_LIMIT = 8 -- messages per window per player
local CALL_COOLDOWN = 3 -- seconds between call attempts per player
local RING_TIMEOUT = 30 -- seconds before an unanswered call is missed
local HISTORY_LIMIT = 50 -- messages kept per conversation

local smartphoneFolder = ReplicatedStorage:FindFirstChild("Smartphone")
if not smartphoneFolder then
	smartphoneFolder = Instance.new("Folder")
	smartphoneFolder.Name = "Smartphone"
	smartphoneFolder.Parent = ReplicatedStorage
end

local remotes = smartphoneFolder:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = smartphoneFolder
end

local function ensureRemote(name, className)
	local existing = remotes:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local getPlayersFn = ensureRemote("GetPlayers", "RemoteFunction")
local getMessagesFn = ensureRemote("GetMessages", "RemoteFunction")
local sendMessage = ensureRemote("SendMessage", "RemoteEvent")
local newMessage = ensureRemote("NewMessage", "RemoteEvent")
local playerListChanged = ensureRemote("PlayerListChanged", "RemoteEvent")
local startCall = ensureRemote("StartCall", "RemoteEvent")
local respondCall = ensureRemote("RespondCall", "RemoteEvent")
local endCallRemote = ensureRemote("EndCall", "RemoteEvent")
local callState = ensureRemote("CallState", "RemoteEvent")

local function getPlayerList()
	local list = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, {
			UserId = player.UserId,
			Name = player.Name,
			DisplayName = player.DisplayName,
		})
	end
	return list
end

local function broadcastPlayerList()
	for _, player in Players:GetPlayers() do
		playerListChanged:FireClient(player, getPlayerList())
	end
end

getPlayersFn.OnServerInvoke = function(_player)
	return getPlayerList()
end

-- ---------------------------------------------------------------------------
-- Messages
-- ---------------------------------------------------------------------------

local messageHistory = {} -- conversationKey -> array of entries
local messageLog = {} -- userId -> { LastAt, Times }

local function conversationKey(userIdA, userIdB)
	if userIdA < userIdB then
		return tostring(userIdA) .. "_" .. tostring(userIdB)
	end
	return tostring(userIdB) .. "_" .. tostring(userIdA)
end

local function allowMessage(userId)
	local now = os.clock()
	local log = messageLog[userId]
	if not log then
		log = { Times = {} }
		messageLog[userId] = log
	end
	if log.LastAt and now - log.LastAt < MESSAGE_COOLDOWN then
		return false
	end
	local recent = {}
	for _, timestamp in ipairs(log.Times) do
		if now - timestamp <= MESSAGE_WINDOW then
			table.insert(recent, timestamp)
		end
	end
	if #recent >= MESSAGE_WINDOW_LIMIT then
		log.Times = recent
		return false
	end
	table.insert(recent, now)
	log.Times = recent
	log.LastAt = now
	return true
end

sendMessage.OnServerEvent = function(player, targetUserId, body)
	if typeof(targetUserId) ~= "number" or typeof(body) ~= "string" then
		return
	end
	if #body < 1 or #body > MAX_MESSAGE_LENGTH then
		return
	end
	if targetUserId == player.UserId then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return -- only players in this server
	end
	if not allowMessage(player.UserId) then
		return
	end

	local entry = {
		SenderUserId = player.UserId,
		Body = body,
		Timestamp = os.time(),
	}
	local key = conversationKey(player.UserId, target.UserId)
	local history = messageHistory[key] or {}
	table.insert(history, entry)
	while #history > HISTORY_LIMIT do
		table.remove(history, 1)
	end
	messageHistory[key] = history

	newMessage:FireClient(player, {
		SenderUserId = player.UserId,
		SenderName = player.Name,
		Body = body,
		Timestamp = entry.Timestamp,
		ConversationWith = target.UserId,
	})
	newMessage:FireClient(target, {
		SenderUserId = player.UserId,
		SenderName = player.Name,
		Body = body,
		Timestamp = entry.Timestamp,
		ConversationWith = player.UserId,
	})
end

getMessagesFn.OnServerInvoke = function(player, targetUserId)
	if typeof(targetUserId) ~= "number" or targetUserId == player.UserId then
		return {}
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return {}
	end
	return messageHistory[conversationKey(player.UserId, target.UserId)] or {}
end

-- ---------------------------------------------------------------------------
-- Calls (simulated in-game calling)
-- ---------------------------------------------------------------------------

local calls = {} -- callId -> call
local callByPlayer = {} -- userId -> callId (any state)
local callCounter = 0
local lastCallAt = {}

local function makeInfo(player)
	return {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
	}
end

local function finishCall(callId, reason)
	local call = calls[callId]
	if not call then
		return
	end
	calls[callId] = nil
	callByPlayer[call.Caller] = nil
	callByPlayer[call.Callee] = nil

	local caller = Players:GetPlayerByUserId(call.Caller)
	local callee = Players:GetPlayerByUserId(call.Callee)
	if caller then
		callState:FireClient(caller, {
			Type = "ended",
			CallId = callId,
			Reason = reason,
			Peer = call.CalleeInfo,
		})
	end
	if callee then
		callState:FireClient(callee, {
			Type = "ended",
			CallId = callId,
			Reason = reason,
			Peer = call.CallerInfo,
		})
	end
end

startCall.OnServerEvent = function(player, targetUserId)
	if typeof(targetUserId) ~= "number" or targetUserId == player.UserId then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return
	end
	if callByPlayer[player.UserId] or callByPlayer[target.UserId] then
		return -- either player is already in a call
	end
	local lastAt = lastCallAt[player.UserId]
	if lastAt and os.clock() - lastAt < CALL_COOLDOWN then
		return
	end
	lastCallAt[player.UserId] = os.clock()

	callCounter = callCounter + 1
	local callId = tostring(callCounter)
	local call = {
		Id = callId,
		Caller = player.UserId,
		Callee = target.UserId,
		CallerInfo = makeInfo(player),
		CalleeInfo = makeInfo(target),
		State = "ringing",
	}
	calls[callId] = call
	callByPlayer[player.UserId] = callId
	callByPlayer[target.UserId] = callId

	callState:FireClient(player, { Type = "ringing", CallId = callId, Peer = call.CalleeInfo })
	callState:FireClient(target, { Type = "incoming", CallId = callId, Peer = call.CallerInfo })

	task.delay(RING_TIMEOUT, function()
		local current = calls[callId]
		if current and current.State == "ringing" then
			finishCall(callId, "missed")
		end
	end)
end

respondCall.OnServerEvent = function(player, callId, accept)
	if typeof(callId) ~= "string" then
		return
	end
	local call = calls[callId]
	if not call or call.State ~= "ringing" then
		return
	end
	if player.UserId ~= call.Callee then
		return -- only the callee can accept or decline
	end
	if accept then
		call.State = "active"
		callState:FireClient(player, { Type = "active", CallId = callId, Peer = call.CallerInfo })
		local caller = Players:GetPlayerByUserId(call.Caller)
		if caller then
			callState:FireClient(caller, { Type = "active", CallId = callId, Peer = call.CalleeInfo })
		end
	else
		finishCall(callId, "declined")
	end
end

endCallRemote.OnServerEvent = function(player, callId)
	if typeof(callId) ~= "string" then
		return
	end
	local call = calls[callId]
	if not call then
		return
	end
	if player.UserId ~= call.Caller and player.UserId ~= call.Callee then
		return
	end
	finishCall(callId, "ended")
end

Players.PlayerRemoved:Connect(function(player)
	for callId, call in pairs(calls) do
		if call.Caller == player.UserId or call.Callee == player.UserId then
			finishCall(callId, "ended")
		end
	end
	messageLog[player.UserId] = nil
	lastCallAt[player.UserId] = nil
	broadcastPlayerList()
end)

Players.PlayerAdded:Connect(function()
	broadcastPlayerList()
end)
