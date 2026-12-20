-- New Neighbours: Smartphone client (LocalScript) - MERGED VERSION
-- Paste this entire file into ONE LocalScript named SmartphoneClient in
-- StarterPlayer > StarterPlayerScripts. All modules are merged inside.

-- ===== Config =====
local Config = (function()
-- New Neighbours: Smartphone configuration (client)
-- Edit this module to customise colours, wallpapers and optional assets.

local Config = {}

-- Base phone frame size in studs-of-UI pixels. The whole UI is scaled to fit
-- the player's viewport automatically, so these never need to change.
Config.PhoneWidth = 360
Config.PhoneHeight = 740

Config.Colors = {
	Bezel = Color3.fromRGB(18, 18, 22),
	Screen = Color3.fromRGB(10, 10, 14),
	Text = Color3.fromRGB(245, 245, 247),
	TextDim = Color3.fromRGB(150, 150, 160),
	Accent = Color3.fromRGB(0, 122, 255),
	BubbleMine = Color3.fromRGB(0, 122, 255),
	BubbleTheirs = Color3.fromRGB(48, 48, 54),
	Surface = Color3.fromRGB(28, 28, 32),
	SurfaceLight = Color3.fromRGB(44, 44, 48),
	Dangerous = Color3.fromRGB(255, 69, 58),
	Success = Color3.fromRGB(52, 199, 89),
	Overlay = Color3.fromRGB(16, 16, 24),
}

-- Wallpapers are pure gradients, so no image assets are required.
Config.Wallpapers = {
	{ Name = "Midnight", ColorA = Color3.fromRGB(48, 48, 84), ColorB = Color3.fromRGB(10, 10, 20) },
	{ Name = "Ocean", ColorA = Color3.fromRGB(0, 110, 160), ColorB = Color3.fromRGB(0, 20, 40) },
	{ Name = "Sunset", ColorA = Color3.fromRGB(255, 94, 98), ColorB = Color3.fromRGB(120, 40, 160) },
	{ Name = "Forest", ColorA = Color3.fromRGB(38, 130, 85), ColorB = Color3.fromRGB(8, 30, 20) },
	{ Name = "Grape", ColorA = Color3.fromRGB(120, 70, 200), ColorB = Color3.fromRGB(25, 12, 50) },
	{ Name = "Mono", ColorA = Color3.fromRGB(70, 70, 78), ColorB = Color3.fromRGB(15, 15, 18) },
}

Config.DefaultWallpaper = 1
Config.DefaultSoundEnabled = true

-- Optional: asset ID of an audio played for message notifications, for example
-- "rbxassetid://123456789". Leave as "" to ship with no notification sound.
Config.NotificationSoundId = ""

-- Optional: custom animation played on the character while the phone is held.
-- Set to an Animation asset ID (number) to physically raise/hold the phone with
-- the character's arms, or 0 to use the built-in first-person raise animation.
-- R15 uses HoldAnimationIdR15, R6 uses HoldAnimationIdR6.
Config.HoldAnimationIdR15 = 0
Config.HoldAnimationIdR6 = 0

Config.MaxMessageLength = 280 -- keep in sync with SmartphoneServer.server.lua
Config.MaxPhotos = 12

return Config

end)()

-- ===== UIKit =====
local UIKit = (function()
-- New Neighbours: Smartphone UI toolkit (client)
-- Generic instance factory with automatic scale support. Every size, position,
-- font size, corner radius and stroke passed in base units is multiplied by the
-- phone UI scale, so the interface fits any viewport (PC and mobile).

local UIKit = {}

function UIKit.ScaleUDim2(size, scale)
	if typeof(size) ~= "UDim2" then
		return size
	end
	return UDim2.new(size.X.Scale, size.X.Offset * scale, size.Y.Scale, size.Y.Offset * scale)
end

-- Props with special handling:
--   CornerRadius = number          -> adds a UICorner (scaled)
--   Gradient = { ColorA, ColorB, Rotation? } -> adds a UIGradient
--   Stroke = { Color, Thickness?, Transparency? } -> adds a UIStroke (scaled)
--   Size / Position (UDim2)        -> offsets scaled
--   TextSize / StrokeThickness     -> scaled
function UIKit.Create(parent, className, props, scale)
	scale = scale or 1
	props = props or {}
	local instance = Instance.new(className)

	for key, value in pairs(props) do
		if key == "CornerRadius" then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, value * scale)
			corner.Parent = instance
		elseif key == "Gradient" then
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new({ value.ColorA, value.ColorB })
			gradient.Rotation = value.Rotation or 90
			gradient.Parent = instance
		elseif key == "Stroke" then
			local stroke = Instance.new("UIStroke")
			stroke.Color = value.Color
			stroke.Thickness = (value.Thickness or 1) * scale
			stroke.Transparency = value.Transparency or 0
			stroke.Parent = instance
		elseif key == "Padding" then
			local padding = Instance.new("UIPadding")
			for paddingSide, paddingValue in pairs(value) do
				padding[paddingSide] = UDim.new(0, paddingValue * scale)
			end
			padding.Parent = instance
		elseif key == "Size" or key == "Position" then
			instance[key] = UIKit.ScaleUDim2(value, scale)
		elseif key == "TextSize" or key == "StrokeThickness" then
			instance[key] = value * scale
		else
			instance[key] = value
		end
	end

	if parent then
		instance.Parent = parent
	end
	return instance
end

return UIKit

end)()

-- ===== ViewModel =====
local ViewModel = (function()
-- New Neighbours: Smartphone first-person view model (client)
-- Clones the equipped tool's parts into an anchored, camera-space model so the
-- phone visibly rises into view when equipped and lowers when unequipped.
-- The equipped tool itself already renders in the character's hand for other
-- players, so no separate world model is needed. R6 and R15 both work.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ViewModel = {}
ViewModel.__index = ViewModel

local HOLD_POSITION = Vector3.new(0.95, -0.75, -2.9)
local HOLD_EULER = Vector3.new(math.rad(4), math.rad(-16), math.rad(3))
local LOW_POSITION = Vector3.new(0.95, -3.4, -2.2)

function ViewModel.new(player)
	return setmetatable({ Player = player }, ViewModel)
end

function ViewModel:IsFirstPerson()
	local character = self.Player.Character
	local head = character and character:FindFirstChild("Head")
	local camera = Workspace.CurrentCamera
	if not head or not camera then
		return false
	end
	return (camera.CFrame.Position - head.Position).Magnitude < 1.5
end

function ViewModel:Show(tool)
	self:HideImmediate()
	if not tool then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	if not handle then
		return
	end
	local handleCFrame = handle.CFrame

	local model = Instance.new("Model")
	model.Name = "SmartphoneViewModel"
	self.Parts = {}
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") then
			local clone = child:Clone()
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.Massless = true
			clone.Parent = model
			table.insert(self.Parts, {
				Part = clone,
				Rel = handleCFrame:ToObjectSpace(child.CFrame),
			})
		end
	end
	model.Parent = Workspace
	self.Model = model

	local raiseValue = Instance.new("NumberValue")
	raiseValue.Name = "Raise"
	raiseValue.Value = 0
	raiseValue.Parent = model
	self.RaiseValue = raiseValue
	self.Hidden = false

	self.Tween = TweenService:Create(raiseValue, TweenInfo.new(0.25, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Value = 1 })
	self.Tween:Play()
	self.Connection = RunService.RenderStepped:Connect(function()
		self:Update()
	end)
end

function ViewModel:Update()
	if not self.Model or not self.RaiseValue or not self.Parts then
		return
	end
	local visible = not self.Hidden and self:IsFirstPerson()
	for _, entry in ipairs(self.Parts) do
		entry.Part.Transparency = visible and 0 or 1
	end
	if not visible then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local t = self.RaiseValue.Value
	local time = os.clock()
	local position = LOW_POSITION:Lerp(HOLD_POSITION, t)
		+ Vector3.new(math.sin(time * 1.4) * 0.01, math.sin(time * 2.1) * 0.015, 0)
	local euler = HOLD_EULER * t
	euler = euler + Vector3.new(0, math.sin(time * 1.1) * 0.01, 0)
	local root = camera.CFrame * CFrame.new(position) * CFrame.fromEulerAnglesXYZ(euler.X, euler.Y, euler.Z)

	for _, entry in ipairs(self.Parts) do
		local rel = entry.Rel
		local relX, relY, relZ = rel:ToEulerAnglesXYZ()
		entry.Part.CFrame = root * CFrame.new(rel.Position) * CFrame.fromEulerAnglesXYZ(relX, relY, relZ)
	end
end

function ViewModel:SetHidden(hidden)
	self.Hidden = hidden
end

function ViewModel:Hide()
	if not self.Model or not self.RaiseValue then
		self:HideImmediate()
		return
	end
	if self.Tween then
		self.Tween:Cancel()
	end
	self.Tween = TweenService:Create(self.RaiseValue, TweenInfo.new(0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { Value = 0 })
	self.Tween:Play()
	self.Tween.Completed:Connect(function()
		self:HideImmediate()
	end)
end

function ViewModel:HideImmediate()
	if self.Connection then
		self.Connection:Disconnect()
		self.Connection = nil
	end
	if self.Tween then
		self.Tween:Cancel()
		self.Tween = nil
	end
	if self.Model then
		self.Model:Destroy()
	end
	self.Model = nil
	self.Parts = nil
	self.RaiseValue = nil
end

return ViewModel

end)()

-- ===== PhoneUI =====
local PhoneUI = (function()
-- New Neighbours: Smartphone phone UI (client)
-- Builds the entire premium phone interface in code under a single ScreenGui
-- ("SmartphoneUI") in PlayerGui. It never touches any existing Studio UI.
-- Apps are registered by the client entry script; a Notifications center app is
-- built in here. All creation goes through UIKit so the UI scales to any screen.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")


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

end)()

-- ===== MessagesApp =====
local MessagesApp = (function()
-- New Neighbours: Messages app (client)
-- Conversation list + real-time chat between players in the same server.
-- All sending and history fetching is validated by the server.

local TextService = game:GetService("TextService")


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

end)()

-- ===== ContactsApp =====
local ContactsApp = (function()
-- New Neighbours: Contacts app (client)
-- Lists every player currently in the same server, with message and call actions.

local Players = game:GetService("Players")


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

end)()

-- ===== CallsApp =====
local CallsApp = (function()
-- New Neighbours: Calls app (client)
-- Simulated in-game calling: outgoing ringing, incoming accept/decline, an
-- active call screen with timer, and a local call recents list.
-- The server validates every call request and state transition.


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

end)()

-- ===== CameraApp =====
local CameraApp = (function()
-- New Neighbours: Camera app (client)
-- Live in-game viewfinder using a ViewportFrame that mirrors the player's camera,
-- a shutter that stores photo snapshots (camera CFrames) in a local album, and an
-- album grid that re-renders each snapshot. No external services are used.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")


local CameraApp = {}
CameraApp.Id = "camera"
CameraApp.Title = "Camera"
CameraApp.Icon = "📷"
CameraApp.Gradient = { ColorA = Color3.fromRGB(140, 140, 150), ColorB = Color3.fromRGB(60, 60, 70) }

local photos = {} -- newest first: { CFrame, Timestamp }
local renderConnection = nil

local function stopPreview()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
end

local function clearPages(pages)
	for _, child in pages:GetChildren() do
		child:Destroy()
	end
end

local function makeCamera(viewportFrame, cframe)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 70
	camera.CFrame = cframe or camera.CFrame
	camera.Parent = viewportFrame
	viewportFrame.CurrentCamera = camera
	return camera
end

local function capture(cam, pages, countLabel, scale)
	countLabel = countLabel or pages:FindFirstChild("PhotoCount")
	table.insert(photos, 1, { CFrame = cam.CFrame, Timestamp = os.time() })
	while #photos > Config.MaxPhotos do
		table.remove(photos)
	end
	if countLabel and countLabel.Parent then
		countLabel.Text = tostring(#photos) .. " / " .. tostring(Config.MaxPhotos)
	end

	local flash = UIKit.Create(pages, "Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0,
	}, scale)
	local tween = TweenService:Create(flash, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		if flash.Parent then
			flash:Destroy()
		end
	end)
end

local showAlbum -- forward declaration

local function showFullPhoto(photo, pages, ui)
	stopPreview()
	clearPages(pages)
	local S = ui.Scale

	local viewer = UIKit.Create(pages, "ViewportFrame", {
		Name = "PhotoViewer",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -72),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		CornerRadius = 14,
	}, S)
	makeCamera(viewer, photo.CFrame)

	local backButton = UIKit.Create(pages, "TextButton", {
		Name = "BackToAlbum",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -56),
		Size = UDim2.fromOffset(160, 44),
		BackgroundColor3 = Config.Colors.SurfaceLight,
		CornerRadius = 22,
		Text = "Back to album",
		TextSize = 15,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
	}, S)
	backButton.Activated:Connect(function()
		showAlbum(pages, ui)
	end)
end

showAlbum = function(pages, ui)
	stopPreview()
	clearPages(pages)
	local S = ui.Scale

	if #photos == 0 then
		UIKit.Create(pages, "TextLabel", {
			Name = "EmptyAlbum",
			Position = UDim2.fromOffset(0, 60),
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Text = "No photos yet. Use the shutter to take one.",
			TextSize = 14,
			Font = Enum.Font.Gotham,
			TextColor3 = Config.Colors.Text,
			TextTransparency = 0.4,
		}, S)
		return
	end

	local scroll = UIKit.Create(pages, "ScrollingFrame", {
		Name = "AlbumGrid",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
	}, S)
	local rows = math.ceil(#photos / 3)
	scroll.CanvasSize = UIKit.ScaleUDim2(UDim2.fromOffset(0, rows * 152), S)

	for index, photo in ipairs(photos) do
		local column = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local x = 8 + column * 112
		local y = 8 + row * 152

		local frame = UIKit.Create(scroll, "ViewportFrame", {
			Name = "Photo" .. index,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(104, 140),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			CornerRadius = 10,
		}, S)
		makeCamera(frame, photo.CFrame)

		local tap = UIKit.Create(scroll, "TextButton", {
			Name = "PhotoTap" .. index,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(104, 140),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}, S)
		tap.Activated:Connect(function()
			showFullPhoto(photo, pages, ui)
		end)
	end
end

local function showCamera(pages, ui)
	stopPreview()
	clearPages(pages)
	local S = ui.Scale

	local preview = UIKit.Create(pages, "ViewportFrame", {
		Name = "Preview",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -100),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		CornerRadius = 18,
	}, S)
	local cam = makeCamera(preview)

	renderConnection = RunService.RenderStepped:Connect(function()
		if not preview.Parent then
			stopPreview()
			return
		end
		local current = Workspace.CurrentCamera
		if current then
			cam.CFrame = current.CFrame
			cam.FieldOfView = current.FieldOfView
		end
	end)

	local shutter = UIKit.Create(pages, "TextButton", {
		Name = "Shutter",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Config.Colors.Text,
		CornerRadius = 32,
		Text = "",
		AutoButtonColor = false,
	}, S)
	UIKit.Create(shutter, "Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = Config.Colors.Bezel,
		CornerRadius = 24,
	}, S)
	shutter.Activated:Connect(function()
		capture(cam, pages, nil, S)
	end)

	UIKit.Create(pages, "TextLabel", {
		Name = "PhotoCount",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 1, -64),
		Size = UDim2.fromOffset(100, 24),
		BackgroundTransparency = 1,
		Text = tostring(#photos) .. " / " .. tostring(Config.MaxPhotos),
		TextSize = 12,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
		TextTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, S)
end

function CameraApp.Open(_self, content, _context, ui)
	local S = ui.Scale

	local tabBar = UIKit.Create(content, "Frame", {
		Name = "TabBar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
	}, S)
	local pages = UIKit.Create(content, "Frame", {
		Name = "Pages",
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		BackgroundTransparency = 1,
		ClipsChildren = true,
	}, S)

	local cameraTab = UIKit.Create(tabBar, "TextButton", {
		Name = "CameraTab",
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.fromOffset(160, 32),
		BackgroundColor3 = Config.Colors.SurfaceLight,
		CornerRadius = 16,
		Text = "Camera",
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
	}, S)
	cameraTab.Activated:Connect(function()
		showCamera(pages, ui)
	end)

	local albumTab = UIKit.Create(tabBar, "TextButton", {
		Name = "AlbumTab",
		Position = UDim2.fromOffset(180, 6),
		Size = UDim2.fromOffset(160, 32),
		BackgroundColor3 = Config.Colors.SurfaceLight,
		CornerRadius = 16,
		Text = "Album",
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextColor3 = Config.Colors.Text,
	}, S)
	albumTab.Activated:Connect(function()
		showAlbum(pages, ui)
	end)

	showCamera(pages, ui)

	return {
		OnExit = function()
			stopPreview()
		end,
	}
end

return CameraApp

end)()

-- ===== SettingsApp =====
local SettingsApp = (function()
-- New Neighbours: Settings app (client)
-- Wallpaper picker (gradient wallpapers, no assets needed) and notification
-- sound preferences. Settings live for the current session only.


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

end)()

-- ===== Client entry =====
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

-- ---------------------------------------------------------------------------
-- Wait for server remotes (created by SmartphoneServer at startup)
-- ---------------------------------------------------------------------------

local smartphoneFolder = waitForChild(ReplicatedStorage, "Smartphone", 15)
if not smartphoneFolder then
	warn("Smartphone: ReplicatedStorage.Smartphone was not created. Is the SmartphoneServer Script inside ServerScriptService?")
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
