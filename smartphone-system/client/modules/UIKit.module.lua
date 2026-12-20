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
