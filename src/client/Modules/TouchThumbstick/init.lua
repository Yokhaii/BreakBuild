--[=[
	TouchThumbstick
	Tells whether a touch is on Roblox's movement thumbstick.

	The Dynamic Thumbstick (default on mobile) takes its touches through ContextActionService,
	so UserInputService still fires them with gameProcessed = false: world taps must check
	this themselves. It starts anywhere in its frame (bottom-left: 40% wide, 2/3 high in
	landscape), so the check uses the real frame from PlayerGui.TouchGui, like the
	PlayerModule does (InputObject.Position against the frame's AbsolutePosition).

	  TouchThumbstick.IsInArea(input.Position) -- true on the movement thumbstick
]=]

local Players = game:GetService("Players")

local TouchThumbstick = {}

local FRAME_NAMES = { "DynamicThumbstickFrame", "ThumbstickFrame" }

local function isInFrame(frame: GuiObject, position: Vector3): boolean
	local topLeft = frame.AbsolutePosition
	local bottomRight = topLeft + frame.AbsoluteSize
	return position.X >= topLeft.X and position.Y >= topLeft.Y
		and position.X <= bottomRight.X and position.Y <= bottomRight.Y
end

function TouchThumbstick.IsInArea(position: Vector3): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
	local controlFrame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	if not controlFrame or not touchGui.Enabled then return false end

	for _, frameName in FRAME_NAMES do
		local frame = controlFrame:FindFirstChild(frameName)
		if frame and frame:IsA("GuiObject") and frame.Visible and isInFrame(frame, position) then
			return true
		end
	end
	return false
end

return TouchThumbstick
