-- New Neighbours: Messages app (client)
-- Conversation list + real-time chat between players in the same server.
-- All sending and history fetching is validated by the server.

local TextService = game:GetService("TextService")

local UIKit = require(script.Parent.Parent.UIKit)
local Config = require(script.Parent.Parent.Config)

local MessagesApp = {}
MessagesApp.Id = "messages"
MessagesApp.Title = "Messages"
MessagesApp.Icon = "✉️"
MessagesApp.Gradient = { ColorA = Color3.fromRGB(80, 200, 120), ColorB = Color3.fromRGB(20, 130, 70) }

local recent = {} -- client-side recent conversation list
local activeConversation = nil
local activeRows = nil
local renderQueue = {}
local rendering = false
local orderCounter = 0

local function nextOrder()
	orderCounter = orderCounter + 1
	return orderCounter
end

local function getPlayerName(context, userId)
	for _, player in ipairs(context.Players or {}) do
		if player.UserId == userId then
			if player.DisplayName and player.DisplayName ~= "" then
				return player.DisplayName
			end
			return player.Name
		end
	end
	return nil
end

local function touchRecent(context, userId, preview)
	local name = getPlayerName(context, userId) or tostring(userId)
	for _, entry in ipairs(recent) do
		if entry.UserId == userId then
			entry.Name = name
			entry.Preview = preview
			entry.Timestamp = os.time()
			return
		end
	end
	table.insert(recent, 1, {
		UserId = userId,
		Name = name,
		Preview = preview,
		Timestamp = os.time(),
	})
	while #recent > 20 do
		table.remove(recent)
	end
end

-- ---------------------------------------------------------------------------
-- Bubble rendering (queued so GetTextSizeAsync yields cannot reorder messages)
-- ---------------------------------------------------------------------------

local function scrollToBottom(rows)
	task.delay(0.05, function()
		if rows.Parent then
			rows.CanvasPosition = Vector2.new(0, rows.CanvasSize.Y)
		end
	end)
end

local function renderBubble(item)
	local rows = item.Rows
	local context = item.Context
	local S = item.Scale
	local entry = item.Entry
	if not rows.Parent or activeConversation ~= item.ConversationUserId then
		return
	end

	local mine = entry.SenderUserId == context.Player.UserId
	local baseFontSize = 15
	local maxTextWidth = 230
	local font = Enum.Font.Gotham

	local ok, textBounds = pcall(function()
		return TextService:GetTextSizeAsync(entry.Body, baseFontSize, font, maxTextWidth)
	end)
	if not ok or typeof(textBounds) ~= "Vector2" then
		textBounds = Vector2.new(maxTextWidth, 40)
	end

	local bubbleWidth = math.clamp(textBounds.X + 24, 60, maxTextWidth + 24)
	local bubbleHeight = textBounds.Y + 16
	local rowHeight = bubbleHeight + 4

	local row = UIKit.Create(rows, "Frame", {
		Name = "Row",
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, rowHeight),
		BackgroundTransparency = 1,
	}, S)
	local bubble = UIKit.Create(row, "Frame", {
		Name = "Bubble",
		AnchorPoint = mine and Vector2.new(1, 0) or Vector2.new(0, 0),
		Position = mine and UDim2.new(1, -8, 0, 2) or UDim2.new(0, 8, 0, 2),
		Size = UDim2.fromOffset(bubbleWidth, bubbleHeight),
		BackgroundColor3 = mine and Config.Colors.BubbleMine or Config.Colors.BubbleTheirs,
		CornerRadius = 18,
	}, S)
	UIKit.Create(bubble, "TextLabel", {
		Name = "Text",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(bubbleWidth - 24, bubbleHeight - 16),
		BackgroundTransparency = 1,
		Text = entry.Body,
		TextWrapped = true,
		TextSize = baseFontSize,
		Font = font,
		TextColor3 = Config.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, S)
	scrollToBottom(rows)
end

local function processQueue()
	while #renderQueue > 0 do
		renderBubble(table.remove(renderQueue, 1))
	end
	rendering = false
end

local function queueBubble(rows, conversationUserId, entry, context, scale)
	table.insert(renderQueue, {
		Rows = rows,
		ConversationUserId = conversationUserId,
		Entry = entry,
		Context = context,
		Scale = scale,
	})
	if not rendering then
		rendering = true
		task.spawn(processQueue)
	end
end

-- ---------------------------------------------------------------------------
-- List view
-- ---------------------------------------------------------------------------

local function sectionHeader(list, text, scale)
	UIKit.Create(list, "TextLabel", {
		Name = "Header",
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -16, 0, 24),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Config.Colors.Text,
		TextTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, scale)
end

local function buildList(content, context, ui)
	activeConversation = nil
	activeRows = nil
	local S = ui.Scale

	local list = UIKit.Create(content, "ScrollingFrame", {
		Name = "ConversationList",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	UIKit.Create(list, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 8 * S),
	}, S)

	if #recent > 0 then
		sectionHeader(list, "Recent", S)
		for _, entry in ipairs(recent) do
			local row = UIKit.Create(list, "TextButton", {
				Name = "RecentRow",
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, -16, 0, 56),
				BackgroundColor3 = Config.Colors.Surface,
				CornerRadius = 14,
				Text = "",
				AutoButtonColor = false,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Name",
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.fromOffset(200, 20),
				BackgroundTransparency = 1,
				Text = entry.Name,
				TextSize = 15,
				Font = Enum.Font.GothamBold,
				TextColor3 = Config.Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Time",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -12, 0, 10),
				Size = UDim2.fromOffset(70, 18),
				BackgroundTransparency = 1,
				Text = os.date("%H:%M", entry.Timestamp),
				TextSize = 11,
				Font = Enum.Font.Gotham,
				TextColor3 = Config.Colors.Text,
				TextTransparency = 0.4,
				TextXAlignment = Enum.TextXAlignment.Right,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Preview",
				Position = UDim2.fromOffset(12, 30),
				Size = UDim2.fromOffset(300, 18),
				BackgroundTransparency = 1,
				Text = entry.Preview,
				TextSize = 12,
				Font = Enum.Font.Gotham,
				TextColor3 = Config.Colors.Text,
				TextTransparency = 0.3,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, S)
			row.Activated:Connect(function()
				ui:OpenApp("messages", { UserId = entry.UserId })
			end)
		end
	end

	sectionHeader(list, "Start a conversation", S)
	local playerCount = 0
	for _, player in ipairs(context.Players or {}) do
		if player.UserId ~= context.Player.UserId then
			playerCount = playerCount + 1
			local name = player.DisplayName ~= "" and player.DisplayName or player.Name
			local row = UIKit.Create(list, "TextButton", {
				Name = "PlayerRow",
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, -16, 0, 48),
				BackgroundColor3 = Config.Colors.Surface,
				CornerRadius = 14,
				Text = "",
				AutoButtonColor = false,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Name",
				Position = UDim2.fromOffset(12, 14),
				Size = UDim2.fromOffset(240, 20),
				BackgroundTransparency = 1,
				Text = name,
				TextSize = 15,
				Font = Enum.Font.Gotham,
				TextColor3 = Config.Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Chevron",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(24, 24),
				BackgroundTransparency = 1,
				Text = "›",
				TextSize = 22,
				Font = Enum.Font.Gotham,
				TextColor3 = Config.Colors.Text,
				TextTransparency = 0.4,
			}, S)
			row.Activated:Connect(function()
				ui:OpenApp("messages", { UserId = player.UserId })
			end)
		end
	end
	if playerCount == 0 then
		UIKit.Create(list, "TextLabel", {
			Name = "Empty",
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -16, 0, 40),
			BackgroundTransparency = 1,
			Text = "No other players in this server",
			TextSize = 14,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextTransparency = 0.4,
		}, S)
	end

	return {
		OnExit = function()
			activeConversation = nil
			activeRows = nil
		end,
	}
end

-- ---------------------------------------------------------------------------
-- Conversation view
-- ---------------------------------------------------------------------------

local function buildConversation(content, context, ui, userId)
	activeConversation = userId
	local S = ui.Scale
	ui:SetTitle(getPlayerName(context, userId) or "Conversation")

	local rows = UIKit.Create(content, "ScrollingFrame", {
		Name = "Messages",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 1, -64),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	activeRows = rows
	UIKit.Create(rows, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 6 * S),
	}, S)

	local inputBar = UIKit.Create(content, "Frame", {
		Name = "InputBar",
		Position = UDim2.new(0, 0, 1, -64),
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundColor3 = Config.Colors.Surface,
	}, S)

	local textBox = UIKit.Create(inputBar, "TextBox", {
		Name = "Input",
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(238, 44),
		BackgroundColor3 = Config.Colors.SurfaceLight,
		CornerRadius = 22,
		Text = "",
		PlaceholderText = "Message",
		PlaceholderColor3 = Config.Colors.TextDim,
		TextSize = 15,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		MultiLine = false,
		ClearTextOnFocus = false,
		Padding = { PaddingLeft = 14, PaddingRight = 14 },
	}, S)

	local sendButton = UIKit.Create(inputBar, "TextButton", {
		Name = "Send",
		Position = UDim2.fromOffset(256, 10),
		Size = UDim2.fromOffset(82, 44),
		BackgroundColor3 = Config.Colors.Accent,
		CornerRadius = 22,
		Text = "Send",
		TextSize = 15,
		Font = Enum.Font.GothamBold,
		TextColor3 = Config.Colors.Text,
	}, S)
	sendButton.Activated:Connect(function()
		local body = textBox.Text
		if #body == 0 then
			return
		end
		textBox.Text = ""
		context.SendMessage(userId, body)
	end)

	local ok, history = pcall(function()
		return context.Remotes.GetMessages:InvokeServer(userId)
	end)
	if ok and typeof(history) == "table" then
		for _, entry in ipairs(history) do
			queueBubble(rows, userId, entry, context, S)
		end
	end

	return {
		Back = function()
			ui:OpenApp("messages")
			return true
		end,
		OnExit = function()
			if activeConversation == userId then
				activeConversation = nil
			end
			if activeRows == rows then
				activeRows = nil
			end
		end,
	}
end

function MessagesApp.Open(_self, content, context, ui, params)
	if typeof(params) == "table" and typeof(params.UserId) == "number" then
		return buildConversation(content, context, ui, params.UserId)
	end
	return buildList(content, context, ui)
end

-- Called by the client entry script for every incoming NewMessage event.
-- Returns true when the message was rendered in the open conversation.
function MessagesApp.OnMessage(payload, context, ui)
	if typeof(payload) ~= "table" or typeof(payload.ConversationWith) ~= "number" then
		return false
	end
	touchRecent(context, payload.ConversationWith, payload.Body)
	if activeConversation == payload.ConversationWith and activeRows and activeRows.Parent then
		queueBubble(activeRows, payload.ConversationWith, {
			SenderUserId = payload.SenderUserId,
			Body = payload.Body,
			Timestamp = payload.Timestamp,
		}, context, ui.Scale)
		return true
	end
	return false
end

return MessagesApp
