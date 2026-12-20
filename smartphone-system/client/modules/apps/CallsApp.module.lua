-- New Neighbours: Calls app (client)
-- Simulated in-game calling: outgoing ringing, incoming accept/decline, an
-- active call screen with timer, and a local call recents list.
-- The server validates every call request and state transition.

local UIKit = require(script.Parent.Parent.UIKit)
local Config = require(script.Parent.Parent.Config)

local CallsApp = {}
CallsApp.Id = "calls"
CallsApp.Title = "Calls"
CallsApp.Icon = "📞"
CallsApp.Gradient = { ColorA = Color3.fromRGB(110, 140, 255), ColorB = Color3.fromRGB(50, 60, 170) }

local recents = {}
local overlay = nil
local overlayParts = {}
local currentCall = nil -- { CallId, Peer, Mode }
local callStartedAt = 0
local activeRecentsList = nil

local function peerName(peer)
	if peer and peer.DisplayName and peer.DisplayName ~= "" then
		return peer.DisplayName
	end
	if peer and peer.Name then
		return peer.Name
	end
	return "Unknown"
end

local function ensureOverlay(ui)
	if overlay and overlay.Parent then
		return
	end
	local host = ui:GetOverlay()
	for _, child in host:GetChildren() do
		child:Destroy()
	end
	local S = ui.Scale
	overlayParts = { Scale = S }
	overlay = UIKit.Create(host, "Frame", {
		Name = "CallOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Config.Colors.Overlay,
		Gradient = { ColorA = Color3.fromRGB(44, 44, 78), ColorB = Config.Colors.Overlay },
		Visible = false,
	}, S)
	overlayParts.Avatar = UIKit.Create(overlay, "TextLabel", {
		Name = "Avatar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.28, 0),
		Size = UDim2.fromOffset(96, 96),
		BackgroundColor3 = Config.Colors.SurfaceLight,
		CornerRadius = 48,
		Text = "?",
		TextSize = 40,
		Font = Enum.Font.GothamBold,
		TextColor3 = Config.Colors.Text,
	}, S)
	overlayParts.Name = UIKit.Create(overlay, "TextLabel", {
		Name = "Name",
		Position = UDim2.new(0, 0, 0.42, 0),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 22,
		Font = Enum.Font.GothamBold,
		TextColor3 = Config.Colors.Text,
	}, S)
	overlayParts.Status = UIKit.Create(overlay, "TextLabel", {
		Name = "Status",
		Position = UDim2.new(0, 0, 0.42, 38),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 15,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
		TextTransparency = 0.3,
	}, S)
	overlayParts.Buttons = UIKit.Create(overlay, "Frame", {
		Name = "Buttons",
		Position = UDim2.new(0, 0, 0.72, 0),
		Size = UDim2.new(1, 0, 0, 90),
		BackgroundTransparency = 1,
	}, S)
end

local function clearButtons()
	if overlayParts.Buttons then
		for _, child in overlayParts.Buttons:GetChildren() do
			child:Destroy()
		end
	end
end

local function makeButton(text, position, color, activated)
	local button = UIKit.Create(overlayParts.Buttons, "TextButton", {
		Name = "CallButton",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = position,
		Size = UDim2.fromOffset(124, 48),
		BackgroundColor3 = color,
		CornerRadius = 24,
		Text = text,
		TextSize = 16,
		Font = Enum.Font.GothamBold,
		TextColor3 = Config.Colors.Text,
	}, overlayParts.Scale or 1)
	button.Activated:Connect(activated)
	return button
end

local function showCall(statusText, name, mode, context)
	overlay.Visible = true
	overlayParts.Avatar.Text = string.sub(name, 1, 1)
	overlayParts.Name.Text = name
	overlayParts.Status.Text = statusText
	clearButtons()

	if mode == "incoming" then
		makeButton("Decline", UDim2.new(0.27, 0, 0, 0), Config.Colors.Dangerous, function()
			context.RespondCall(currentCall.CallId, false)
		end)
		makeButton("Accept", UDim2.new(0.73, 0, 0, 0), Config.Colors.Success, function()
			context.RespondCall(currentCall.CallId, true)
		end)
	else
		makeButton("End", UDim2.new(0.5, 0, 0, 0), Config.Colors.Dangerous, function()
			if currentCall then
				context.EndCall(currentCall.CallId)
			end
		end)
	end
end

local function startTimer(callId)
	task.spawn(function()
		while currentCall and currentCall.CallId == callId and currentCall.Mode == "active" do
			local elapsed = os.clock() - callStartedAt
			local minutes = math.floor(elapsed / 60)
			local seconds = math.floor(elapsed % 60)
			if overlayParts.Status then
				overlayParts.Status.Text = string.format("%d:%02d", minutes, seconds)
			end
			task.wait(1)
		end
	end)
end

local function buildRecents(context, ui)
	if not activeRecentsList or not activeRecentsList.Parent then
		return
	end
	for _, child in activeRecentsList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local S = ui.Scale
	if #recents == 0 then
		UIKit.Create(activeRecentsList, "TextLabel", {
			Name = "Empty",
			LayoutOrder = 0,
			Size = UDim2.new(1, -16, 0, 40),
			BackgroundTransparency = 1,
			Text = "No recent calls",
			TextSize = 14,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextTransparency = 0.4,
		}, S)
		return
	end
	for index, entry in ipairs(recents) do
		local icon = "↙"
		local iconColor = Config.Colors.Accent
		if entry.Type == "outgoing" then
			icon = "↗"
			iconColor = Config.Colors.Success
		elseif entry.Type == "missed" or entry.Type == "declined" then
			icon = "✕"
			iconColor = Config.Colors.Dangerous
		end
		local row = UIKit.Create(activeRecentsList, "TextButton", {
			Name = "RecentCall",
			LayoutOrder = index,
			Size = UDim2.new(1, -16, 0, 52),
			BackgroundColor3 = Config.Colors.Surface,
			CornerRadius = 14,
			Text = "",
			AutoButtonColor = false,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Icon",
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
			Text = icon,
			TextSize = 18,
			Font = Enum.Font.Gotham,
			TextColor3 = iconColor,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(44, 16),
			Size = UDim2.fromOffset(180, 20),
			BackgroundTransparency = 1,
			Text = entry.Name,
			TextSize = 15,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Time",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 16),
			Size = UDim2.fromOffset(70, 18),
			BackgroundTransparency = 1,
			Text = os.date("%H:%M", entry.Timestamp),
			TextSize = 11,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, S)
		row.Activated:Connect(function()
			context.StartCall(entry.UserId)
		end)
	end
end

function CallsApp.Open(_self, content, context, ui)
	local S = ui.Scale
	activeRecentsList = UIKit.Create(content, "ScrollingFrame", {
		Name = "RecentsList",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	UIKit.Create(activeRecentsList, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 8 * S),
	}, S)
	buildRecents(context, ui)
	return {
		OnExit = function()
			activeRecentsList = nil
		end,
	}
end

function CallsApp.HandleCallState(payload, context, ui)
	if typeof(payload) ~= "table" then
		return
	end
	ensureOverlay(ui)
	local peer = payload.Peer or {}
	local name = peerName(peer)

	if payload.Type == "ringing" then
		currentCall = { CallId = payload.CallId, Peer = peer, Mode = "outgoing" }
		showCall("Calling...", name, "outgoing", context)
	elseif payload.Type == "incoming" then
		ui:Open()
		currentCall = { CallId = payload.CallId, Peer = peer, Mode = "incoming" }
		showCall("Incoming call", name, "incoming", context)
	elseif payload.Type == "active" then
		if currentCall and currentCall.CallId == payload.CallId then
			currentCall.Mode = "active"
		else
			currentCall = { CallId = payload.CallId, Peer = peer, Mode = "active" }
		end
		callStartedAt = os.clock()
		showCall("Connected", name, "active", context)
		startTimer(payload.CallId)
	elseif payload.Type == "ended" then
		local mode = currentCall and currentCall.Mode or "incoming"
		local callType = "incoming"
		if payload.Reason == "missed" then
			callType = "missed"
		elseif payload.Reason == "declined" and mode == "incoming" then
			callType = "declined"
		elseif mode == "outgoing" then
			callType = "outgoing"
		end
		table.insert(recents, 1, {
			UserId = peer.UserId,
			Name = name,
			Type = callType,
			Timestamp = os.time(),
		})
		while #recents > 20 do
			table.remove(recents)
		end
		buildRecents(context, ui)

		currentCall = nil
		clearButtons()
		overlay.Visible = true
		local statusText = "Call ended"
		if payload.Reason == "missed" then
			statusText = "Missed call"
		elseif payload.Reason == "declined" then
			statusText = "Call declined"
		end
		overlayParts.Status.Text = statusText
		task.delay(1.2, function()
			if overlay and not currentCall then
				overlay.Visible = false
			end
		end)
	end
end

return CallsApp
