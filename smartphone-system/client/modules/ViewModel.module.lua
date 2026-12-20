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
