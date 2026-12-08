--[[
	BucketController.lua
	Buckets, client side (see .claude/building-system-instructions.md, section 13):
	- While an empty bucket (IronBucket) is equipped, the liquid under the cursor within
	  BucketConfig.Range is targeted: a Breaking Area liquid block, one of our own liquid blocks
	  in the BuildingArea (both outlined), or the Outside river
	- Click / tap on a target: BucketService:Fill(kind, id). The server swaps the bucket for
	  WaterBucket / LavaBucket in the same slot.
	- Pouring a filled bucket goes through BuildingController's building mode (liquidBlock).
	Liquid blocks are in a collision group the usual raycasts skip, so this raycast uses
	BucketConfig.LiquidQueryCollisionGroup to hit them.
]]

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

-- Knit packages
local Knit = require(ReplicatedStorage.Packages.Knit)

-- Player
local player = Players.LocalPlayer
local mouse = player:GetMouse()

-- Data & Config
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BucketConfig = require(ReplicatedStorage.Shared.Config.BucketConfig)
local WaterZones = require(ReplicatedStorage.Shared.Utils.WaterZones)

-- BucketController
local BucketController = Knit.CreateController({
	Name = "BucketController",
})

-- Constants
local RAY_LENGTH = 1000
local ERROR_COLOR = Color3.fromRGB(255, 80, 80)

type Target = {
	kind: string, -- "Global" | "Placed" | "River"
	id: any, -- grid key | blockId | clicked point (Vector3)
	part: BasePart?, -- liquid block to outline (none for the river)
}

-- Private variables
local BucketService
local InventoryController
local TextNotificationController
local hoveredTarget: Target? = nil
local highlight: Highlight? = nil
local isFilling = false
local isMobile = false

--|| Private Functions ||--

-- Item config of the equipped empty bucket, nil otherwise
local function getEquippedEmptyBucket()
	local inventory = InventoryController and InventoryController:GetInventory()
	local slot = inventory and inventory.EquippedSlot
	if not slot or slot == 0 then return nil end
	local item = inventory.Hotbar[slot]
	local itemConfig = item and ItemData.GetItem(item.itemName)
	if itemConfig and itemConfig.bucketFills then
		return itemConfig
	end
	return nil
end

-- Liquid under a screen point, within Range of the character
local function detectTargetAt(screenX: number, screenY: number): Target?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local ray = Workspace.CurrentCamera:ScreenPointToRay(screenX, screenY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.CollisionGroup = BucketConfig.LiquidQueryCollisionGroup

	local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if not result or (result.Position - root.Position).Magnitude > BucketConfig.Range then
		return nil
	end

	local part = result.Instance
	if part:GetAttribute(BucketConfig.LiquidTypeAttribute) then
		local globalKey = part:GetAttribute(BucketConfig.GlobalLiquidKeyAttribute)
		if globalKey then
			return { kind = "Global", id = globalKey, part = part }
		end
		local blockId = part:FindFirstChild("BlockId")
		local playerId = part:FindFirstChild("PlayerId")
		if blockId and playerId and playerId.Value == player.UserId then
			return { kind = "Placed", id = blockId.Value, part = part }
		end
		return nil
	end

	-- The river parts can't be hit (CanQuery false): the ray stops on the river bed under them
	if WaterZones.IsInWater(result.Position + Vector3.new(0, 0.5, 0)) then
		return { kind = "River", id = result.Position }
	end
	return nil
end

local function setHoveredTarget(target: Target?)
	hoveredTarget = target

	local part = target and target.part
	if highlight and highlight.Adornee == part then return end
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	if part then
		highlight = Instance.new("Highlight")
		highlight.FillTransparency = 1
		highlight.OutlineColor = BucketConfig.HighlightColor
		highlight.OutlineTransparency = BucketConfig.HighlightOutlineTransparency
		highlight.Adornee = part
		highlight.Parent = part
	end
end

local function fillAt(screenX: number, screenY: number)
	if isFilling or not getEquippedEmptyBucket() then return end

	local target = detectTargetAt(screenX, screenY)
	if not target then return end

	isFilling = true
	BucketService:Fill(target.kind, target.id)
		:andThen(function(success, errorMsg)
			if not success and errorMsg and TextNotificationController then
				TextNotificationController:Show(errorMsg, ERROR_COLOR)
			end
		end)
		:catch(warn)
		:finally(function()
			isFilling = false
		end)
end

--|| Event Handlers ||--

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end

	if input.UserInputType == Enum.UserInputType.Touch then
		fillAt(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isMobile then
		fillAt(mouse.X, mouse.Y)
	end
end

local function onHeartbeat()
	if isMobile or not getEquippedEmptyBucket() then
		setHoveredTarget(nil)
		return
	end
	setHoveredTarget(detectTargetAt(mouse.X, mouse.Y))
end

--|| Public Functions ||--

-- Liquid aimed with an empty bucket (desktop hover), nil otherwise
function BucketController:GetTarget(): Target?
	return hoveredTarget
end

-- Would a click / tap at this screen point fill the equipped empty bucket?
function BucketController:HasTargetAt(screenX: number, screenY: number): boolean
	return getEquippedEmptyBucket() ~= nil and detectTargetAt(screenX, screenY) ~= nil
end

--|| Knit Lifecycle ||--

function BucketController:KnitStart()
	BucketService = Knit.GetService("BucketService")
	InventoryController = Knit.GetController("InventoryController")
	TextNotificationController = Knit.GetController("TextNotificationController")

	-- Platform detection: mobile = touch without a physical mouse (same as BreakingController)
	isMobile = UserInputService.TouchEnabled

	UserInputService.InputBegan:Connect(onInputBegan)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return BucketController
