local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Knit = require(ReplicatedStorage.Packages.Knit)

local ClientBaseBlueprint = require(script.Parent.BaseBlueprint)

-- Passive generator: the billboard shows the tank (stored/maxStored Electricity) and the next one's
-- timer. Clicking the completed Windmill collects the Electricity (PassiveBlueprintService).
-- While the tank has room, the sails turn around the axle.
local WindMill = {}
WindMill.__index = WindMill
setmetatable(WindMill, { __index = ClientBaseBlueprint })

local REFRESH_INTERVAL = 0.25
local ERROR_COLOR = Color3.fromRGB(255, 80, 80)
local SAIL_PREFIX = "WindMill_Sail" -- parts of the completed model that turn with the sails
local SAIL_AXIS_NAME = "SailAxis" -- Attachment at the hub, its Z axis = the axle
local SPIN_SPEED = math.rad(45) -- degrees per second
-- The server's placement wave (BaseBlueprint:_PlayPlacementAnimation) moves every part for
-- 0.05s per part + 0.4s: the sails are captured once they are back in place
local WAVE_TIME_PER_PART = 0.05
local WAVE_SETTLE_TIME = 0.5

local function formatTime(secs: number): string
	secs = math.ceil(secs)
	local mins = math.floor(secs / 60)
	local displaySecs = secs % 60
	return mins > 0 and string.format("%d:%02d", mins, displaySecs) or string.format("%ds", displaySecs)
end

function WindMill.new(data)
	local self = ClientBaseBlueprint.new(data)
	setmetatable(self, WindMill)
	self._PassiveState = nil -- { stored, maxStored, interval, secsRemaining? }
	self._NextAt = nil -- os.clock() of the next Electricity (nil = tank full)
	self._RefreshThread = nil
	-- Streaming can unload the sail parts and bring back new instances: re-checked each frame
	self._SpinConnection = nil
	self._SailParts = nil -- { [BasePart] = CFrame relative to the axle }
	self._SailAxis = nil
	self._SailModel = nil
	self._SailModelSeenAt = 0
	self._SpinAngle = 0
	return self
end

function WindMill:SetModel(model: Model)
	ClientBaseBlueprint.SetModel(self, model)

	Knit.GetService("PassiveBlueprintService"):GetState(self.Id):andThen(function(state)
		if state then
			self:SetPassiveState(state)
		end
	end)
end

function WindMill:SetPassiveState(state)
	self._PassiveState = state
	self._NextAt = state.secsRemaining and os.clock() + state.secsRemaining or nil
	self:_Refresh()

	if not self._RefreshThread then
		self._RefreshThread = task.spawn(function()
			while self._PassiveState do
				task.wait(REFRESH_INTERVAL)
				self:_Refresh()
			end
		end)
	end
end

function WindMill:_Refresh()
	local state = self._PassiveState
	if not state then return end

	local secsRemaining = self._NextAt and math.max(0, self._NextAt - os.clock())
	local progress = secsRemaining and 1 - secsRemaining / state.interval or 1
	self:ShowCraftingProgress(progress)

	local label = self._CraftingTimeLabel
	if label then
		-- Tank (Electricity waiting / maxStored) + time until the next one
		local timeText = secsRemaining and formatTime(secsRemaining) or "Full"
		label.Text = string.format("%d/%d · %s", state.stored, state.maxStored, timeText)
	end

	self:_SetSpinning(self._NextAt ~= nil and self:_GetCompletedModel() ~= nil)
end

--|| Sails ||--

function WindMill:_SetSpinning(isSpinning: boolean)
	if isSpinning and not self._SpinConnection then
		self._SpinConnection = RunService.RenderStepped:Connect(function(dt)
			self:_SpinSails(dt)
		end)
	elseif not isSpinning and self._SpinConnection then
		self._SpinConnection:Disconnect()
		self._SpinConnection = nil
	end
end

-- Remember the sail parts and their CFrame around the axle
function WindMill:_CaptureSails(model: Model): boolean
	local axis = model:FindFirstChild(SAIL_AXIS_NAME, true)
	if not axis or not axis:IsA("Attachment") then return false end

	local parts = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #SAIL_PREFIX) == SAIL_PREFIX then
			table.insert(parts, part)
		end
	end
	if #parts == 0 then return false end

	self._SailAxis = axis.WorldCFrame
	self._SailParts = {}
	for _, part in ipairs(parts) do
		self._SailParts[part] = self._SailAxis:ToObjectSpace(part.CFrame)
	end
	self._SpinAngle = 0
	return true
end

function WindMill:_SpinSails(dt: number)
	local model = self:_GetCompletedModel()
	if not model then return end

	if model ~= self._SailModel then
		self._SailModel = model
		self._SailModelSeenAt = os.clock()
		self._SailParts = nil
	end
	if not self._SailParts then
		local partCount = 0
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then partCount += 1 end
		end
		if os.clock() - self._SailModelSeenAt < partCount * WAVE_TIME_PER_PART + WAVE_SETTLE_TIME then
			return
		end
	end

	local valid = self._SailParts ~= nil
	if valid then
		for part in pairs(self._SailParts) do
			if not part.Parent then
				valid = false
				break
			end
		end
	end
	if not valid and not self:_CaptureSails(model) then return end

	self._SpinAngle = (self._SpinAngle + SPIN_SPEED * dt) % (2 * math.pi)
	local rotated = self._SailAxis * CFrame.Angles(0, 0, self._SpinAngle)
	for part, offset in pairs(self._SailParts) do
		part.CFrame = rotated * offset
	end
end

--|| Interaction ||--

function WindMill:_OnInteract(player)
	local TextNotificationController = Knit.GetController("TextNotificationController")

	Knit.GetService("PassiveBlueprintService"):Collect(self.Id):andThen(function(collected, remaining)
		if remaining > 0 then
			TextNotificationController:Show("Inventory full!", ERROR_COLOR)
		elseif collected == 0 then
			TextNotificationController:Show("The Windmill hasn't made any Electricity yet")
		end
	end)
end

function WindMill:Destroy()
	self._PassiveState = nil
	self._RefreshThread = nil
	self:_SetSpinning(false)
	ClientBaseBlueprint.Destroy(self)
end

return WindMill
