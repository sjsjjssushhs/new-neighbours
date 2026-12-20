-- New Neighbours: Contacts app (client)
-- Lists every player currently in the same server, with message and call actions.

local Players = game:GetService("Players")

local UIKit = require(script.Parent.Parent.UIKit)
local Config = require(script.Parent.Parent.Config)

local ContactsApp = {}
ContactsApp.Id = "contacts"
ContactsApp.Title = "Contacts"
ContactsApp.Icon = "📇"
ContactsApp.Gradient = { ColorA = Color3.fromRGB(90, 160, 255), ColorB = Color3.fromRGB(30, 80, 180) }

local activeList = nil

local function displayName(player)
	if player.DisplayName and player.DisplayName ~= "" then
		return player.DisplayName
	end
	return player.Name
end

local function buildRows(context, ui)
	if not activeList or not activeList.Parent then
		return
	end
	for _, child in activeList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local S = ui.Scale
	local order = 0
	local playerCount = 0

	for _, player in ipairs(context.Players or {}) do
		if player.UserId ~= context.Player.UserId then
			playerCount = playerCount + 1
			order = order + 1
			local name = displayName(player)

			local row = UIKit.Create(activeList, "Frame", {
				Name = "ContactRow",
				LayoutOrder = order,
				Size = UDim2.new(1, -16, 0, 60),
				BackgroundTransparency = 1,
			}, S)

			local avatar = UIKit.Create(row, "Image", {
				Name = "Avatar",
				Position = UDim2.fromOffset(0, 10),
				Size = UDim2.fromOffset(40, 40),
				BackgroundColor3 = Config.Colors.SurfaceLight,
				CornerRadius = 20,
			}, S)
			local initial = UIKit.Create(avatar, "TextLabel", {
				Name = "Initial",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = string.sub(name, 1, 1),
				TextSize = 18,
				Font = Enum.Font.GothamBold,
				TextColor3 = Config.Colors.Text,
			}, S)
			task.spawn(function()
				local ok, thumbnail = pcall(function()
					return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
				end)
				if ok and avatar.Parent then
					avatar.Image = thumbnail
					initial.TextTransparency = 1
				end
			end)

			UIKit.Create(row, "TextLabel", {
				Name = "Name",
				Position = UDim2.fromOffset(52, 10),
				Size = UDim2.fromOffset(150, 20),
				BackgroundTransparency = 1,
				Text = name,
				TextSize = 15,
				Font = Enum.Font.GothamBold,
				TextColor3 = Config.Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}, S)
			UIKit.Create(row, "TextLabel", {
				Name = "Username",
				Position = UDim2.fromOffset(52, 32),
				Size = UDim2.fromOffset(150, 16),
				BackgroundTransparency = 1,
				Text = "@" .. player.Name,
				TextSize = 12,
				Font = Enum.Font.Gotham,
				TextColor3 = Config.Colors.Text,
				TextTransparency = 0.4,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, S)

			local messageButton = UIKit.Create(row, "TextButton", {
				Name = "MessageButton",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -52, 0, 10),
				Size = UDim2.fromOffset(44, 40),
				BackgroundColor3 = Config.Colors.SurfaceLight,
				CornerRadius = 12,
				Text = "✉️",
				TextSize = 18,
				AutoButtonColor = false,
			}, S)
			messageButton.Activated:Connect(function()
				ui:OpenApp("messages", { UserId = player.UserId })
			end)

			local callButton = UIKit.Create(row, "TextButton", {
				Name = "CallButton",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -104, 0, 10),
				Size = UDim2.fromOffset(44, 40),
				BackgroundColor3 = Config.Colors.SurfaceLight,
				CornerRadius = 12,
				Text = "📞",
				TextSize = 18,
				AutoButtonColor = false,
			}, S)
			callButton.Activated:Connect(function()
				context.StartCall(player.UserId)
			end)
		end
	end

	if playerCount == 0 then
		UIKit.Create(activeList, "TextLabel", {
			Name = "Empty",
			LayoutOrder = order + 1,
			Size = UDim2.new(1, -16, 0, 40),
			BackgroundTransparency = 1,
			Text = "No other players in this server",
			TextSize = 14,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextTransparency = 0.4,
		}, S)
	end
end

function ContactsApp.Open(_self, content, context, ui)
	local S = ui.Scale
	activeList = UIKit.Create(content, "ScrollingFrame", {
		Name = "ContactList",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	UIKit.Create(activeList, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 8 * S),
	}, S)

	task.spawn(function()
		local ok, list = pcall(function()
			return context.Remotes.GetPlayers:InvokeServer()
		end)
		if ok and typeof(list) == "table" then
			context.Players = list
		end
		buildRows(context, ui)
	end)

	return {
		OnExit = function()
			activeList = nil
		end,
	}
end

function ContactsApp.OnPlayerListChanged(list, context, ui)
	context.Players = list
	if activeList and activeList.Parent then
		buildRows(context, ui)
	end
end

return ContactsApp
