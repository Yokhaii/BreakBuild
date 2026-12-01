--[[
	CombatController.lua
	Fighting system, client side (see .claude/combat-system-instructions.md). No hitboxes:
	- While a sword is equipped, the mob under the cursor within CombatConfig.AttackRange is
	  aimed: its client mob class shows the outline highlight and the health bar
	- Click / tap: swing (Humanoid_SwordSwing, cooldown from the sword's attackSpeed) and,
	  on a mob in range, CombatService:Attack(mobId). Damage, knockback and drops are server side,
	  the hit flash and the death come back through the mob's attributes.
]]

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

-- Knit packages
local Packages = ReplicatedStorage.Packages
local Knit = require(Packages.Knit)
local Animation = require(Packages.Animation)

-- Player
local player = Players.LocalPlayer
local mouse = player:GetMouse()

-- Data & Config
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local MobConfig = require(ReplicatedStorage.Shared.Config.MobConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

-- CombatController
local CombatController = Knit.CreateController({
	Name = "CombatController",
})

-- Constants
local SWING_ANIMATION = "Humanoid_SwordSwing"
local RAY_LENGTH = 1000

-- Private variables
local CombatService
local InventoryController
local MobController
local aimedModel: Model? = nil
local lastSwingAt = 0
local isMobile = false

--|| Private Functions ||--

-- Item config of the equipped sword, nil otherwise
local function getEquippedSword()
	local inventory = InventoryController and InventoryController:GetInventory()
	local slot = inventory and inventory.EquippedSlot
	if not slot or slot == 0 then return nil end
	local item = inventory.Hotbar[slot]
	local itemConfig = item and ItemData.GetItem(item.itemName)
	if itemConfig and itemConfig.isCombatTool then
		return itemConfig
	end
	return nil
end

local function getMobModel(instance: Instance): Model?
	local current = instance
	while current and current ~= Workspace do
		if current:IsA("Model") and current:GetAttribute(MobConfig.Attributes.MobId) then
			return current
		end
		current = current.Parent
	end
	return nil
end

-- Living mob under a screen point, within AttackRange of the character
local function detectMobAt(screenX: number, screenY: number): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local ray = Workspace.CurrentCamera:ScreenPointToRay(screenX, screenY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	if not result then return nil end

	local model = getMobModel(result.Instance)
	if not model or model:GetAttribute(MobConfig.Attributes.Dead) then return nil end
	if (result.Position - root.Position).Magnitude > CombatConfig.AttackRange then return nil end
	return model
end

local function setAimedModel(model: Model?)
	if model == aimedModel then return end
	local previous = aimedModel and MobController:GetMob(aimedModel)
	if previous then
		previous:SetAimed(false)
	end
	aimedModel = model
	local current = model and MobController:GetMob(model)
	if current then
		current:SetAimed(true)
	end
end

-- Swing at a screen point; hits the mob there if one is in range
local function attackAt(screenX: number, screenY: number)
	local sword = getEquippedSword()
	if not sword then return end

	local now = os.clock()
	if now - lastSwingAt < CombatConfig.BaseAttackCooldown / (sword.attackSpeed or 1) then return end
	lastSwingAt = now

	local character = player.Character
	if character then
		Animation:PlayAnim(SWING_ANIMATION, character)
	end

	local model = detectMobAt(screenX, screenY)
	if isMobile then
		setAimedModel(model)
	end
	if model then
		CombatService:Attack(model:GetAttribute(MobConfig.Attributes.MobId))
	end
end

--|| Event Handlers ||--

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end

	if input.UserInputType == Enum.UserInputType.Touch then
		attackAt(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isMobile then
		attackAt(mouse.X, mouse.Y)
	end
end

local function onHeartbeat()
	if not getEquippedSword() then
		setAimedModel(nil)
		return
	end

	if isMobile then
		-- Touch: the mob aimed by the last tap, until it dies or gets out of range
		if aimedModel then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local mobRoot = aimedModel.PrimaryPart
			if not aimedModel.Parent or aimedModel:GetAttribute(MobConfig.Attributes.Dead) or not root or not mobRoot
				or (mobRoot.Position - root.Position).Magnitude > CombatConfig.AttackRange + CombatConfig.ServerRangeTolerance then
				setAimedModel(nil)
			end
		end
	else
		setAimedModel(detectMobAt(mouse.X, mouse.Y))
	end
end

--|| Public Functions ||--

-- Mob model aimed with a sword (in range, alive), nil otherwise
function CombatController:GetAimedMob(): Model?
	return aimedModel
end

--|| Knit Lifecycle ||--

function CombatController:KnitStart()
	CombatService = Knit.GetService("CombatService")
	InventoryController = Knit.GetController("InventoryController")
	MobController = Knit.GetController("MobController")

	-- Platform detection: mobile = touch without a physical mouse (same as BreakingController)
	isMobile = UserInputService.TouchEnabled

	-- Loaded on spawn, so the first swing doesn't wait for the animation download
	local function preloadSwing(character: Model)
		Animation:PreloadAnimation(SWING_ANIMATION, character)
	end
	player.CharacterAdded:Connect(preloadSwing)
	if player.Character then
		preloadSwing(player.Character)
	end

	UserInputService.InputBegan:Connect(onInputBegan)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return CombatController
