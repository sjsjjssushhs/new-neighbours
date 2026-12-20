-- New Neighbours: Smartphone phone UI (client)
-- Builds the entire premium phone interface in code under a single ScreenGui
-- ("SmartphoneUI") in PlayerGui. It never touches any existing Studio UI.
-- Apps are registered by the client entry script; a Notifications center app is
-- built in here. All creation goes through UIKit so the UI scales to any screen.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIKit = require(script.Parent.UIKit)

local PhoneUI = {}
PhoneUI.__index = PhoneUI

local BASE_WIDTH = 360
local BASE_HEIGHT = 740
local SCREEN_WIDTH = 348
local SCREEN_HEIGHT = 728
local STATUS_BAR_HEIGHT = 44
local NAV_BAR_HEIGHT = 44
local HOME_AREA_HEIGHT = 30

local function formatTime(timestamp)
	return os.date("%H:%M", timestamp)
end

function PhoneUI.new(player, context, apps)
	local self = setmetatable({}, PhoneUI)
	self.Player = player
	self.Context = context
	self.Config = context.Config
	self.Apps = apps
	self.Scale = 1
	self.Opened = false
	self.CurrentApp = nil
	self.CurrentParams = nil
	self.CurrentPage = nil
	self.Notifications = {}
	self.BatteryLevel = 100
	self.OnCloseRequested = nil
	self.CurrentBanner = nil

	-- Built-in notifications center app, appended after the real apps.
	table.insert(self.Apps, {
		Id = "notifications",
		Title = "Notifications",
		Icon = "🔔",
		Gradient = { ColorA = Color3.fromRGB(120, 120, 130), ColorB = Color3.fromRGB(60, 60, 70) },
		Open = function(content)
			return self:BuildNotificationsPage(content)
		end,
	})

	self.Scale = self:ComputeScale()
	self:CreateGui()
	self:StartLoops()

	self:ConnectViewport()

	return self
end

function PhoneUI:ConnectViewport()
	if self.ViewportConnection then
		self.ViewportConnection:Disconnect()
		self.ViewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	self.ViewportConnection = camera.ViewportSizeChanged:Connect(function()
		task.delay(0.5, function()
			local newScale = self:ComputeScale()
			if math.abs(newScale - self.Scale) > 0.05 then
				self:Rebuild()
			end
		end)
	end)
end

function PhoneUI:ComputeScale()
	local camera = Workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize
	if not viewport or viewport.Y <= 0 then
		return self.Scale or 1
	end
	local scale = math.min(1, (viewport.Y - 32) / BASE_HEIGHT, (viewport.X - 32) / BASE_WIDTH)
	return math.max(0.35, scale)
end

function PhoneUI:GetApp(appId)
	for _, app in ipairs(self.Apps) do
		if app.Id == appId then
			return app
		end
	end
	return nil
end

function PhoneUI:CreateGui()
	local S = self.Scale
	local Config = self.Config
	local Colors = Config.Colors
	local playerGui = self.Player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "SmartphoneUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	self.Gui = gui

	local frame = UIKit.Create(gui, "Frame", {
		Name = "PhoneFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1.05, 0),
		Size = UDim2.fromOffset(BASE_WIDTH, BASE_HEIGHT),
		BackgroundColor3 = Colors.Bezel,
		CornerRadius = 48,
		Visible = false,
	}, S)
	self.PhoneFrame = frame

	local screen = UIKit.Create(frame, "Frame", {
		Name = "Screen",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SCREEN_WIDTH, SCREEN_HEIGHT),
		BackgroundColor3 = Colors.Screen,
		CornerRadius = 42,
		ClipsChildren = true,
	}, S)
	self.Screen = screen

	local wallpaperIndex = self.Context.Settings.WallpaperIndex or 1
	local wallpaper = Config.Wallpapers[wallpaperIndex] or Config.Wallpapers[1]
	local wallpaperFrame = UIKit.Create(screen, "Frame", {
		Name = "Wallpaper",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = wallpaper.ColorB,
		Gradient = { ColorA = wallpaper.ColorA, ColorB = wallpaper.ColorB },
	}, S)
	self.WallpaperGradient = wallpaperFrame:FindFirstChildOfClass("UIGradient")

	-- Status bar
	UIKit.Create(screen, "Frame", {
		Name = "StatusBar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, STATUS_BAR_HEIGHT),
		BackgroundTransparency = 1,
	}, S)

	self.ClockLabel = UIKit.Create(screen, "TextLabel", {
		Name = "Clock",
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.fromOffset(100, 24),
		BackgroundTransparency = 1,
		Text = os.date("%H:%M"),
		TextSize = 15,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, S)

	self.BatteryText = UIKit.Create(screen, "TextLabel", {
		Name = "BatteryText",
		Position = UDim2.new(1, -116, 0, 14),
		Size = UDim2.fromOffset(44, 24),
		BackgroundTransparency = 1,
		Text = self.BatteryLevel .. "%",
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, S)

	local batteryOutline = UIKit.Create(screen, "Frame", {
		Name = "BatteryOutline",
		Position = UDim2.new(1, -64, 0, 16),
		Size = UDim2.fromOffset(26, 13),
		BackgroundTransparency = 1,
		CornerRadius = 3,
		Stroke = { Color = Colors.Text, Thickness = 1, Transparency = 0.2 },
	}, S)
	self.BatteryFill = UIKit.Create(batteryOutline, "Frame", {
		Name = "BatteryFill",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.fromOffset(22, 7),
		BackgroundColor3 = Colors.Success,
		CornerRadius = 1,
	}, S)
	UIKit.Create(screen, "Frame", {
		Name = "BatteryCap",
		Position = UDim2.new(1, -37, 0, 20),
		Size = UDim2.fromOffset(2, 5),
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.3,
		CornerRadius = 1,
	}, S)

	local closeButton = UIKit.Create(screen, "TextButton", {
		Name = "CloseButton",
		Position = UDim2.new(1, -30, 0, 10),
		Size = UDim2.fromOffset(22, 24),
		BackgroundTransparency = 1,
		Text = "⌄",
		TextSize = 18,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Colors.Text,
		AutoButtonColor = false,
	}, S)
	closeButton.Activated:Connect(function()
		if self.OnCloseRequested then
			self.OnCloseRequested()
		else
			self:Close()
		end
	end)

	-- Navigation bar (visible inside apps)
	local navBar = UIKit.Create(screen, "Frame", {
		Name = "NavBar",
		Position = UDim2.fromOffset(0, STATUS_BAR_HEIGHT),
		Size = UDim2.new(1, 0, 0, NAV_BAR_HEIGHT),
		BackgroundTransparency = 1,
		Visible = false,
	}, S)
	self.NavBar = navBar

	local backButton = UIKit.Create(navBar, "TextButton", {
		Name = "BackButton",
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.fromOffset(40, 28),
		BackgroundTransparency = 1,
		Text = "‹",
		TextSize = 26,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Colors.Text,
		AutoButtonColor = false,
	}, S)
	backButton.Activated:Connect(function()
		self:OnBack()
	end)

	self.NavTitle = UIKit.Create(navBar, "TextLabel", {
		Name = "NavTitle",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(220, NAV_BAR_HEIGHT),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 17,
		Font = Enum.Font.GothamBold,
		TextColor3 = Colors.Text,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, S)

	-- App content
	self.Content = UIKit.Create(screen, "Frame", {
		Name = "Content",
		Position = UDim2.fromOffset(0, STATUS_BAR_HEIGHT),
		Size = UDim2.fromOffset(SCREEN_WIDTH, SCREEN_HEIGHT - STATUS_BAR_HEIGHT - HOME_AREA_HEIGHT),
		BackgroundTransparency = 1,
		ClipsChildren = true,
	}, S)

	-- Home indicator
	local homeButton = UIKit.Create(screen, "TextButton", {
		Name = "HomeIndicator",
		Position = UDim2.new(0.5, -60, 1, -26),
		Size = UDim2.fromOffset(120, 20),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, S)
	UIKit.Create(homeButton, "Frame", {
		Name = "Bar",
		Position = UDim2.fromOffset(0, 7),
		Size = UDim2.fromScale(1, 0.25),
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.35,
		CornerRadius = 3,
	}, S)
	homeButton.Activated:Connect(function()
		self:GoHome()
	end)

	-- System overlay (call screens live here, above everything in the screen)
	self.Overlay = UIKit.Create(screen, "Frame", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, S)

	-- Created last so notification banners render above the phone frame.
	self.BannerLayer = UIKit.Create(gui, "Frame", {
		Name = "BannerLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, S)
end

function PhoneUI:StartLoops()
	task.spawn(function()
		while self.Gui and self.Gui.Parent do
			self:UpdateClock()
			task.wait(15)
		end
	end)
	task.spawn(function()
		while self.Gui and self.Gui.Parent do
			task.wait(60)
			if not (self.Gui and self.Gui.Parent) then
				break
			end
			-- Simulated battery: drains while the phone is in use, charges when away.
			if self.Opened then
				self.BatteryLevel = math.max(0, self.BatteryLevel - 1)
			else
				self.BatteryLevel = math.min(100, self.BatteryLevel + 2)
			end
			self:UpdateBattery()
		end
	end)
end

function PhoneUI:UpdateClock()
	if not self.ClockLabel or not self.ClockLabel.Parent then
		return
	end
	self.ClockLabel.Text = os.date("%H:%M")
	if self.BigClock and self.BigClock.Parent then
		self.BigClock.Text = os.date("%H:%M")
	end
	if self.DateLabel and self.DateLabel.Parent then
		self.DateLabel.Text = os.date("%A, %B %d")
	end
end

function PhoneUI:UpdateBattery()
	if not self.BatteryFill or not self.BatteryFill.Parent then
		return
	end
	self.BatteryText.Text = self.BatteryLevel .. "%"
	local width = 22 * (self.BatteryLevel / 100)
	self.BatteryFill.Size = UIKit.ScaleUDim2(UDim2.fromOffset(width, 7), self.Scale)
	if self.BatteryLevel <= 20 then
		self.BatteryFill.BackgroundColor3 = self.Config.Colors.Dangerous
	else
		self.BatteryFill.BackgroundColor3 = self.Config.Colors.Success
	end
end

function PhoneUI:IsOpen()
	return self.Opened
end

function PhoneUI:Open()
	if self.Opened then
		return
	end
	self.Opened = true
	self.PhoneFrame.Visible = true
	self.PhoneFrame.Position = UDim2.new(0.5, 0, 1.05, 0)
	if self.PositionTween then
		self.PositionTween:Cancel()
	end
	self.PositionTween = TweenService:Create(self.PhoneFrame, TweenInfo.new(0.25, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.5, 0),
	})
	self.PositionTween:Play()
	self:GoHome()
end

function PhoneUI:Close()
	if not self.Opened then
		return
	end
	self.Opened = false
	self:ExitCurrentPage()
	self.CurrentApp = nil
	self.CurrentParams = nil
	if self.PositionTween then
		self.PositionTween:Cancel()
	end
	self.PositionTween = TweenService:Create(self.PhoneFrame, TweenInfo.new(0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 1.05, 0),
	})
	self.PositionTween:Play()
	self.PositionTween.Completed:Connect(function()
		if not self.Opened and self.PhoneFrame then
			self.PhoneFrame.Visible = false
		end
	end)
end

function PhoneUI:Rebuild()
	local wasOpen = self.Opened
	local appId = self.CurrentApp
	local params = self.CurrentParams
	self:ExitCurrentPage()
	if self.Gui then
		self.Gui:Destroy()
	end
	self.Opened = false
	self.CurrentApp = nil
	self.CurrentPage = nil
	self.Scale = self:ComputeScale()
	self:CreateGui()
	self:ConnectViewport()
	if wasOpen then
		self:Open()
		if appId then
			self:OpenApp(appId, params)
		end
	end
end

function PhoneUI:ExitCurrentPage()
	if self.CurrentPage and self.CurrentPage.OnExit then
		pcall(function()
			self.CurrentPage.OnExit(self.CurrentPage)
		end)
	end
	self.CurrentPage = nil
end

function PhoneUI:ClearContent()
	for _, child in self.Content:GetChildren() do
		child:Destroy()
	end
end

function PhoneUI:SetContentLayout(inApp)
	local S = self.Scale
	if inApp then
		self.Content.Position = UIKit.ScaleUDim2(UDim2.fromOffset(0, STATUS_BAR_HEIGHT + NAV_BAR_HEIGHT), S)
		self.Content.Size = UIKit.ScaleUDim2(UDim2.fromOffset(SCREEN_WIDTH, SCREEN_HEIGHT - STATUS_BAR_HEIGHT - NAV_BAR_HEIGHT - HOME_AREA_HEIGHT), S)
	else
		self.Content.Position = UIKit.ScaleUDim2(UDim2.fromOffset(0, STATUS_BAR_HEIGHT), S)
		self.Content.Size = UIKit.ScaleUDim2(UDim2.fromOffset(SCREEN_WIDTH, SCREEN_HEIGHT - STATUS_BAR_HEIGHT - HOME_AREA_HEIGHT), S)
	end
end

function PhoneUI:SetTitle(text)
	if self.NavTitle then
		self.NavTitle.Text = text
	end
end

function PhoneUI:GoHome()
	self:ExitCurrentPage()
	self:ClearContent()
	self.CurrentApp = nil
	self.CurrentParams = nil
	self.NavBar.Visible = false
	self:SetContentLayout(false)
	self:BuildHome(self.Content)
end

function PhoneUI:OpenApp(appId, params)
	local app = self:GetApp(appId)
	if not app then
		warn("SmartphoneUI: unknown app " .. tostring(appId))
		return
	end
	if not self.Opened then
		self:Open()
	end
	self:ExitCurrentPage()
	self:ClearContent()
	self.CurrentApp = appId
	self.CurrentParams = params
	self.NavBar.Visible = true
	self:SetTitle(app.Title)
	self:SetContentLayout(true)

	local S = self.Scale
	local page = UIKit.Create(self.Content, "Frame", {
		Name = appId .. "Page",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, S)
	page.Position = UIKit.ScaleUDim2(UDim2.fromOffset(30, 0), S)
	local tween = TweenService:Create(page, TweenInfo.new(0.18, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UIKit.ScaleUDim2(UDim2.fromOffset(0, 0), S),
	})
	tween:Play()

	local ok, pageApi = pcall(app.Open, app, page, self.Context, self, params)
	if not ok then
		warn("SmartphoneUI: app " .. appId .. " failed to open: " .. tostring(pageApi))
		pageApi = nil
	end
	self.CurrentPage = pageApi
end

function PhoneUI:OnBack()
	if self.CurrentPage and self.CurrentPage.Back then
		local ok, handled = pcall(function()
			return self.CurrentPage:Back()
		end)
		if ok and handled then
			return
		end
	end
	self:GoHome()
end

function PhoneUI:BuildHome(content)
	local S = self.Scale
	local Colors = self.Config.Colors
	local home = UIKit.Create(content, "Frame", {
		Name = "Home",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, S)

	self.BigClock = UIKit.Create(home, "TextLabel", {
		Name = "BigClock",
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 60),
		BackgroundTransparency = 1,
		Text = os.date("%H:%M"),
		TextSize = 54,
		Font = Enum.Font.GothamBold,
		TextColor3 = Colors.Text,
	}, S)
	self.DateLabel = UIKit.Create(home, "TextLabel", {
		Name = "Date",
		Position = UDim2.fromOffset(0, 90),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		Text = os.date("%A, %B %d"),
		TextSize = 16,
		Font = Enum.Font.Gotham,
		TextColor3 = Colors.Text,
		TextTransparency = 0.35,
	}, S)

	local iconSize = 62
	local gapX = 20
	local rowGap = 26
	local labelHeight = 20
	local totalWidth = 4 * iconSize + 3 * gapX
	local startX = (SCREEN_WIDTH - totalWidth) / 2
	local startY = 146

	for index, app in ipairs(self.Apps) do
		local column = (index - 1) % 4
		local row = math.floor((index - 1) / 4)
		local x = startX + column * (iconSize + gapX)
		local y = startY + row * (iconSize + labelHeight + rowGap)

		local icon = UIKit.Create(home, "TextButton", {
			Name = app.Id .. "Icon",
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(iconSize, iconSize),
			BackgroundColor3 = app.Gradient.ColorB,
			Gradient = app.Gradient,
			CornerRadius = 16,
			Text = app.Icon,
			TextSize = 30,
			TextColor3 = Colors.Text,
			AutoButtonColor = false,
		}, S)
		icon.Activated:Connect(function()
			self:OpenApp(app.Id)
		end)

		UIKit.Create(home, "TextLabel", {
			Name = app.Id .. "Label",
			Position = UDim2.fromOffset(x - 8, y + iconSize + 2),
			Size = UDim2.fromOffset(iconSize + 16, labelHeight),
			BackgroundTransparency = 1,
			Text = app.Title,
			TextSize = 12,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
		}, S)
	end
end

function PhoneUI:SetWallpaper(index)
	local wallpapers = self.Config.Wallpapers
	if index < 1 or index > #wallpapers then
		return
	end
	self.Context.Settings.WallpaperIndex = index
	local wallpaper = wallpapers[index]
	if self.WallpaperGradient then
		self.WallpaperGradient.Color = ColorSequence.new({ wallpaper.ColorA, wallpaper.ColorB })
	end
end

function PhoneUI:GetOverlay()
	return self.Overlay
end

-- ---------------------------------------------------------------------------
-- Notifications
-- ---------------------------------------------------------------------------

function PhoneUI:ShowNotification(options)
	table.insert(self.Notifications, 1, {
		Title = options.Title,
		Body = options.Body,
		Timestamp = os.time(),
		OnTap = options.OnTap,
	})
	while #self.Notifications > 20 do
		table.remove(self.Notifications)
	end
	self:ShowBanner(options)
end

function PhoneUI:ShowBanner(options)
	if self.CurrentBanner then
		self.CurrentBanner:Destroy()
		self.CurrentBanner = nil
	end
	local S = self.Scale
	local Colors = self.Config.Colors

	local banner = UIKit.Create(self.BannerLayer, "TextButton", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -80),
		Size = UDim2.fromOffset(340, 64),
		BackgroundColor3 = Color3.fromRGB(44, 44, 50),
		BackgroundTransparency = 0.05,
		CornerRadius = 18,
		Text = "",
		AutoButtonColor = false,
	}, S)
	self.CurrentBanner = banner

	UIKit.Create(banner, "TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.fromOffset(308, 20),
		BackgroundTransparency = 1,
		Text = options.Title,
		TextSize = 15,
		Font = Enum.Font.GothamBold,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, S)
	UIKit.Create(banner, "TextLabel", {
		Name = "Body",
		Position = UDim2.fromOffset(16, 32),
		Size = UDim2.fromOffset(308, 20),
		BackgroundTransparency = 1,
		Text = options.Body,
		TextSize = 13,
		Font = Enum.Font.Gotham,
		TextColor3 = Colors.Text,
		TextTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, S)

	local function dismiss()
		if not banner.Parent then
			return
		end
		local tween = TweenService:Create(banner, TweenInfo.new(0.2), { Position = UDim2.new(0.5, 0, 0, -80 * S) })
		tween:Play()
		tween.Completed:Connect(function()
			if banner.Parent then
				banner:Destroy()
			end
			if self.CurrentBanner == banner then
				self.CurrentBanner = nil
			end
		end)
	end

	banner.Activated:Connect(function()
		dismiss()
		if options.OnTap then
			options.OnTap()
		end
	end)

	local tween = TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 10 * S),
	})
	tween:Play()

	task.delay(5, dismiss)
end

function PhoneUI:BuildNotificationsPage(content)
	local S = self.Scale
	local Colors = self.Config.Colors

	local list = UIKit.Create(content, "ScrollingFrame", {
		Name = "NotificationList",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
	}, S)
	UIKit.Create(list, "UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim2.fromOffset(0, 8 * S),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, S)

	if #self.Notifications == 0 then
		UIKit.Create(list, "TextLabel", {
			Name = "Empty",
			LayoutOrder = 0,
			Position = UDim2.fromOffset(0, 40),
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Text = "No notifications",
			TextSize = 15,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
			TextTransparency = 0.4,
		}, S)
		return {}
	end

	for index, entry in ipairs(self.Notifications) do
		local row = UIKit.Create(list, "TextButton", {
			Name = "Notification" .. index,
			LayoutOrder = index,
			Size = UDim2.new(1, -16, 0, 64),
			BackgroundColor3 = Colors.Surface,
			CornerRadius = 14,
			Text = "",
			AutoButtonColor = false,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Title",
			Position = UDim2.fromOffset(12, 8),
			Size = UDim2.fromOffset(220, 20),
			BackgroundTransparency = 1,
			Text = entry.Title,
			TextSize = 15,
			Font = Enum.Font.GothamBold,
			TextColor3 = Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Time",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 10),
			Size = UDim2.fromOffset(70, 18),
			BackgroundTransparency = 1,
			Text = formatTime(entry.Timestamp),
			TextSize = 11,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
			TextTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, S)
		UIKit.Create(row, "TextLabel", {
			Name = "Body",
			Position = UDim2.fromOffset(12, 32),
			Size = UDim2.fromOffset(300, 20),
			BackgroundTransparency = 1,
			Text = entry.Body,
			TextSize = 13,
			Font = Enum.Font.Gotham,
			TextColor3 = Colors.Text,
			TextTransparency = 0.25,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, S)
		row.Activated:Connect(function()
			if entry.OnTap then
				entry.OnTap()
			end
		end)
	end

	return {}
end

function PhoneUI:Destroy()
	if self.ViewportConnection then
		self.ViewportConnection:Disconnect()
	end
	if self.Gui then
		self.Gui:Destroy()
	end
end

return PhoneUI
