-- New Neighbours: Camera app (client)
-- Live in-game viewfinder using a ViewportFrame that mirrors the player's camera,
-- a shutter that stores photo snapshots (camera CFrames) in a local album, and an
-- album grid that re-renders each snapshot. No external services are used.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIKit = require(script.Parent.Parent.UIKit)
local Config = require(script.Parent.Parent.Config)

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
