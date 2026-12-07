local ServerBaseBlueprint = require(script.Parent.BaseBlueprint)

-- Passive structure that burns fuel: production, fuel and collection are handled by
-- PassiveBlueprintService. The fire and the turning drill are client visuals (client Driller class)
local Driller = {}
Driller.__index = Driller
setmetatable(Driller, { __index = ServerBaseBlueprint })

function Driller.new(data)
	local self = ServerBaseBlueprint.new(data)
	setmetatable(self, Driller)

	self.IsActive = false

	self.OnCompleted:Connect(function()
		self:_OnDrillerCompleted()
	end)

	if self.CompletedAt > 0 then
		self:_OnDrillerCompleted()
	elseif self:IsComplete() then
		self.CompletedAt = os.time()
		self:_OnDrillerCompleted()
	end

	return self
end

function Driller:_OnDrillerCompleted()
	self.IsActive = true
end

function Driller:CanPlayerUse(playerId: number): boolean
	return self.IsActive and playerId == self.OwnerId
end

function Driller:DestroyModel()
	self.IsActive = false
	ServerBaseBlueprint.DestroyModel(self)
end

return Driller
