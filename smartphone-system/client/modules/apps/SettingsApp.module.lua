-- New Neighbours: Settings app (client)
-- Wallpaper picker (gradient wallpapers, no assets needed) and notification
-- sound preferences. Settings live for the current session only.

local UIKit = require(script.Parent.Parent.UIKit)
local Config = require(script.Parent.Parent.Config)

local SettingsApp = {}
SettingsApp.Id = "settings"
SettingsApp.Title = "Settings"
SettingsApp.Icon = "⚙️"
SettingsApp.Gradient = { ColorA = Color3.fromRGB(140, 140, 150), ColorB = Color3.fromRGB(70, 70, 80) }

local function sectionHeader(list, text, scale)
	UIKit.Create(list, "TextLabel", {
		Name = "Header",
		LayoutOrder = 0,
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

function SettingsApp.Open(_self, content, context, ui)
	local S = ui.Scale
	local Colors = Config.Colors
	local settings = context.Settings

	local list = UIKit.Create(content, "ScrollingFrame", {
		Name = "SettingsList",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	local layout = UIKit.Create(list, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 12 * S),
	}, S)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- Wallpaper picker
	sectionHeader(list, "Wallpaper", S)
	local picker = UIKit.Create(list, "Frame", {
		Name = "WallpaperPicker",
		LayoutOrder = 1,
		Size = UDim2.new(1, -16, 0, 148),
		BackgroundTransparency = 1,
	}, S)
	local selected = settings.WallpaperIndex or Config.DefaultWallpaper
	for index, wallpaper in ipairs(Config.Wallpapers) do
		local column = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local swatch = UIKit.Create(picker, "TextButton", {
			Name = "Wallpaper" .. index,
			Position = UDim2.fromOffset(column * 116, row * 76),
			Size = UDim2.fromOffset(100, 64),
			BackgroundColor3 = wallpaper.ColorB,
			Gradient = { ColorA = wallpaper.ColorA, ColorB = wallpaper.ColorB },
			CornerRadius = 12,
			Text = "",
			AutoButtonColor = false,
			Stroke = index == selected and { Color = Colors.Accent, Thickness = 3 } or nil,
		}, S)
		swatch.Activated:Connect(function()
			ui:SetWallpaper(index)
			ui:OpenApp("settings")
		end)
	end

	-- Notification sound
	sectionHeader(list, "Notifications", S)
	local soundRow = UIKit.Create(list, "Frame", {
		Name = "SoundRow",
		LayoutOrder = 2,
		Size = UDim2.new(1, -16, 0, 56),
		BackgroundColor3 = Colors.Surface,
		CornerRadius = 14,
	}, S)
	UIKit.Create(soundRow, "TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(12, 18),
		Size = UDim2.fromOffset(200, 20),
		BackgroundTransparency = 1,
		Text = "Message sounds",
		TextSize = 15,
		Font = Enum.Font.Gotham,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, S)
	local toggle = UIKit.Create(soundRow, "TextButton", {
		Name = "Toggle",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(64, 40),
		BackgroundColor3 = settings.SoundEnabled and Colors.Success or Colors.SurfaceLight,
		CornerRadius = 20,
		Text = settings.SoundEnabled and "On" or "Off",
		TextSize = 14,
		Font = Enum.Font.GothamBold,
		TextColor3 = Colors.Text,
	}, S)
	toggle.Activated:Connect(function()
		settings.SoundEnabled = not settings.SoundEnabled
		ui:OpenApp("settings")
	end)

	if Config.NotificationSoundId == "" then
		UIKit.Create(list, "TextLabel", {
			Name = "SoundNote",
			LayoutOrder = 3,
			Size = UDim2.new(1, -16, 0, 36),
			BackgroundTransparency = 1,
			Text = "No sound asset is configured. Set Config.NotificationSoundId to enable message sounds.",
			TextSize = 12,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
			TextTransparency = 0.4,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, S)
	end

	-- About
	sectionHeader(list, "About", S)
	local aboutRows = {
		"New Neighbours Smartphone v1.0",
		"Battery indicator is simulated for gameplay.",
		"Photos, settings and call history reset when you leave.",
		"Message history is kept in memory until the server restarts.",
	}
	for index, text in ipairs(aboutRows) do
		UIKit.Create(list, "TextLabel", {
			Name = "About" .. index,
			LayoutOrder = 10 + index,
			Size = UDim2.new(1, -16, 0, 20),
			BackgroundTransparency = 1,
			Text = text,
			TextSize = 12,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
			TextTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
		}, S)
	end

	return {}
end

return SettingsApp
