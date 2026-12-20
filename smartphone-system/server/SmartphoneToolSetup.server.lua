-- New Neighbours: Smartphone tool setup
-- Creates the black Smartphone Tool inside StarterPack at server startup, so no
-- manual model building is required. If a tool named "Smartphone" already exists
-- in StarterPack, this script does nothing (safe to keep after manual setup).
-- Players already in the server when it first runs also receive a clone.

local Players = game:GetService("Players")

local TOOL_NAME = "Smartphone"

local function createPart(name, size, color, material, cframe, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CFrame = cframe
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = parent
	return part
end

local function buildTool()
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "Smartphone"
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 2.2, 0.12)
	handle.Color = Color3.fromRGB(24, 24, 28)
	handle.Material = Enum.Material.Plastic
	handle.CanCollide = false
	handle.CanQuery = false
	handle.Parent = tool

	local base = handle.CFrame

	-- Front face is +Z of the handle. The client view model relies on this.
	local screen = createPart(
		"Screen",
		Vector3.new(0.9, 2.04, 0.02),
		Color3.fromRGB(8, 8, 12),
		Enum.Material.Glass,
		base * CFrame.new(0, 0, 0.07),
		tool
	)
	createPart(
		"Speaker",
		Vector3.new(0.3, 0.03, 0.02),
		Color3.fromRGB(0, 0, 0),
		Enum.Material.Glass,
		base * CFrame.new(0, 1.02, 0.07),
		tool
	)
	createPart(
		"CameraModule",
		Vector3.new(0.34, 0.34, 0.03),
		Color3.fromRGB(40, 40, 46),
		Enum.Material.Plastic,
		base * CFrame.new(-0.28, 0.88, -0.075),
		tool
	)
	createPart(
		"Lens",
		Vector3.new(0.14, 0.14, 0.02),
		Color3.fromRGB(0, 0, 0),
		Enum.Material.Glass,
		base * CFrame.new(-0.28, 0.88, -0.095),
		tool
	)
	createPart(
		"Flash",
		Vector3.new(0.1, 0.06, 0.02),
		Color3.fromRGB(240, 230, 200),
		Enum.Material.Glass,
		base * CFrame.new(-0.28, 0.62, -0.075),
		tool
	)
	createPart(
		"PowerButton",
		Vector3.new(0.03, 0.28, 0.06),
		Color3.fromRGB(60, 60, 66),
		Enum.Material.Plastic,
		base * CFrame.new(0.515, 0.45, 0),
		tool
	)
	createPart(
		"VolumeButton",
		Vector3.new(0.03, 0.3, 0.06),
		Color3.fromRGB(60, 60, 66),
		Enum.Material.Plastic,
		base * CFrame.new(-0.515, 0.1, 0),
		tool
	)

	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") and child ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = child
			weld.Parent = child
		end
	end

	-- Keep the screen reference alive for clarity; all parts are welded above.
	screen.CanQuery = false
	return tool
end

local starterPack = Players:FindFirstChild("StarterPack")
if starterPack and not starterPack:FindFirstChild(TOOL_NAME) then
	buildTool().Parent = starterPack
end

-- Players who joined before this script ran do not get a StarterPack copy.
for _, player in Players:GetPlayers() do
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack and not backpack:FindFirstChild(TOOL_NAME) then
		local character = player.Character
		if not (character and character:FindFirstChild(TOOL_NAME)) then
			local existing = starterPack and starterPack:FindFirstChild(TOOL_NAME)
			if existing then
				existing:Clone().Parent = backpack
			end
		end
	end
end
