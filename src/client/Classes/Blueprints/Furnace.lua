local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Knit = require(ReplicatedStorage.Packages.Knit)

local ClientBaseBlueprint = require(script.Parent.BaseBlueprint)

local Furnace = {}
Furnace.__index = Furnace
setmetatable(Furnace, { __index = ClientBaseBlueprint })

function Furnace.new(data)
	local self = ClientBaseBlueprint.new(data)
	setmetatable(self, Furnace)
	-- Fire part and light we turned on. With streaming they can unload and come back as
	-- new instances (emitters off again) while the model stays, so they are re-checked each tick.
	self._firePart = nil
	self._fireLight = nil
	return self
end

local function setFireEnabled(model, enabled: boolean)
	if not model then return end
	-- Every ParticleEmitter under the Fire part
	local fire = model:FindFirstChild("Fire", true)
	if fire then
		for _, v in ipairs(fire:GetDescendants()) do
			if v:IsA("ParticleEmitter") then v.Enabled = enabled end
		end
	end
	local light = model:FindFirstChildWhichIsA("Light", true)
	if light then light.Enabled = enabled end
end

function Furnace:OnCrafting(progress: number)
	local model = self:_GetLiveModel()
	if not model then return end

	local firePart = model:FindFirstChild("Fire", true)
	local light = model:FindFirstChildWhichIsA("Light", true)
	if firePart == self._firePart and light == self._fireLight then return end

	self._firePart = firePart
	self._fireLight = light
	setFireEnabled(model, true)
end

function Furnace:_StopFire()
	setFireEnabled(self:_GetLiveModel(), false)
	self._firePart = nil
	self._fireLight = nil
end

function Furnace:OnCraftReceived()
	self:_StopFire()
end

-- The billboard goes away when the station has nothing left (no craft, no output)
function Furnace:HideCraftingProgress()
	ClientBaseBlueprint.HideCraftingProgress(self)
	self:_StopFire()
end

function Furnace:_OnInteract(player)
	local UIController = Knit.GetController("UIController")
	local InventoryController = Knit.GetController("InventoryController")
	local CraftingController = Knit.GetController("CraftingController")

	if UIController and InventoryController and CraftingController then
		UIController:SetCurrentFrame("Furnace")
		InventoryController:OpenBackpack()
		CraftingController:StartSession(self.Id)
	end
end

return Furnace
