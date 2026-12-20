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
