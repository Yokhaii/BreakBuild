--[[
	BreakingService.lua
	Unified breaking system that handles breaking ANY breakable object
	- Breakables are registered by spawner services (GlobalBreakingAreaService, TreeService, etc.)
	- Each breakable has: id, materialType, dropItem, dropAmount, position
	- Handles breaking progress, tool validation, and item drops
	- Supports both per-player and global (shared) breakables
]]

-- Knit Packages
local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Data & Config
local MaterialData = require(ReplicatedStorage.Shared.Data.MaterialData)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BreakingConfig = require(ReplicatedStorage.Shared.Config.BreakingConfig)

-- Services (to be initialized)
local InventoryService

local BreakingService = Knit.CreateService({
	Name = "BreakingService",
	Client = {
		-- Signals for client
		BreakablesInitialized = Knit.CreateSignal(), -- (breakables table)
		BreakableRegistered = Knit.CreateSignal(), -- (breakableData)
		BreakableUnregistered = Knit.CreateSignal(), -- (breakableId)
		BreakingStarted = Knit.CreateSignal(), -- (breakableId)
		BreakingProgress = Knit.CreateSignal(), -- (breakableId, progress 0-1)
		BreakingStopped = Knit.CreateSignal(), -- (breakableId)
		BreakableBroken = Knit.CreateSignal(), -- (breakableId, dropItem, position)
		StreakUpdated = Knit.CreateSignal(), -- (step 0-3, blocks broken in a row, bonus 0-1, isIdle)
	},
	-- Server-side signal for spawner services to listen to
	BreakableDestroyed = nil, -- (player, breakableId, dropItem, position, dropAmount, isGlobal) — created in KnitInit
})

-- Types
export type BreakableConfig = {
	materialType: string, -- For break time and tool tier checking
	dropItem: string, -- Item to give when broken
	dropAmount: number?, -- How many to give (default 1)
	position: Vector3, -- World position
	part: Instance, -- The actual part/model to destroy
	customBreakTime: number?, -- Override break time (optional)
	onBroken: ((player: Player, breakableId: string) -> ())?, -- Custom callback when broken
}

type RuntimeBreakable = {
	id: string,
	materialType: string,
	dropItem: string,
	dropAmount: number,
	position: Vector3,
	part: Instance,
	customBreakTime: number?,
	onBroken: ((player: Player, breakableId: string) -> ())?,
}

type BreakingState = {
	breakableId: string,
	startTime: number,
	totalBreakTime: number,
	toolConfig: any,
}

type StreakState = {
	activeTime: number, -- Seconds spent actively breaking since the streak began
	idleTime: number, -- Seconds since the player last broke anything
	isIdle: boolean, -- Not breaking: the reset countdown is running
	step: number, -- 0 = warming up, 1..#StreakStepBonuses
	blocks: number, -- Blocks broken in a row (warm-up included)
}

-- Private variables
local playerBreakables: {[Player]: {[string]: RuntimeBreakable}} = {} -- Registered breakables per player
local playerBreaking: {[Player]: BreakingState} = {} -- Currently breaking state per player

-- Global breakables (shared across all players)
local globalBreakables: {[string]: RuntimeBreakable} = {}
local globalBreaking: {[Player]: BreakingState} = {}

-- Breaking streak per player (nil = no streak)
local playerStreaks: {[Player]: StreakState} = {}

-- Signal module for server-side events
local Signal = require(ReplicatedStorage.Packages.Signal)

--|| Private Functions ||--

-- Bare hand config (used when no tool is equipped)
local BARE_HAND_CONFIG = {
	isBreakingTool = true,
	toolTier = BreakingConfig.BareHandToolTier,
	breakSpeed = BreakingConfig.BareHandBreakSpeed,
	isBareHand = true,
}

-- Get player's currently equipped tool config (returns bare hand config if no tool)
local function getEquippedToolConfig(player: Player): any
	if not InventoryService then return BARE_HAND_CONFIG end

	local inventory = InventoryService:GetInventory(player)
	if not inventory or inventory.EquippedSlot == nil then return BARE_HAND_CONFIG end

	-- Hammer (slot 0)
	if inventory.EquippedSlot == 0 then
		local hammerConfig = ItemData.GetItem("Hammer")
		if hammerConfig and hammerConfig.isBreakingTool then
			return hammerConfig
		end
		return BARE_HAND_CONFIG
	end

	local equippedItem = inventory.Hotbar[inventory.EquippedSlot]
	if not equippedItem then return BARE_HAND_CONFIG end

	local itemConfig = ItemData.GetItem(equippedItem.itemName)
	if not itemConfig or not itemConfig.isBreakingTool then return BARE_HAND_CONFIG end

	return itemConfig
end

-- Check if tool can break material (tier + category)
local function canToolBreakMaterial(toolConfig: any, materialType: string): boolean
	if toolConfig.canBreakAll then
		return true
	end
	return MaterialData.CanToolBreak(toolConfig.toolTier, materialType, toolConfig.toolCategory)
end

-- Give item to player inventory
local function giveItemToPlayer(player: Player, itemName: string, amount: number)
	if not InventoryService then
		warn("[BreakingService] InventoryService not initialized!")
		return
	end

	local success = InventoryService:AddItem(player, itemName, amount)
	if not success then
		warn("[BreakingService] Failed to add item to inventory:", itemName)
	end
end

-- Get all breakables data for client
local function getBreakablesData(player: Player): {[string]: {materialType: string, position: Vector3}}
	local data = {}
	local breakables = playerBreakables[player]
	if not breakables then return data end

	for id, breakable in pairs(breakables) do
		data[id] = {
			materialType = breakable.materialType,
			position = breakable.position,
		}
	end

	return data
end

--|| Breaking Streak ||--

-- Break time reduction from the player's current streak step (0 = none)
local function getStreakBonus(player: Player): number
	local streak = playerStreaks[player]
	if not streak or streak.step == 0 then return 0 end
	return BreakingConfig.StreakStepBonuses[streak.step]
end

local function fireStreakUpdated(player: Player)
	local streak = playerStreaks[player]
	if streak then
		BreakingService.Client.StreakUpdated:Fire(player, streak.step, streak.blocks, getStreakBonus(player), streak.isIdle)
	else
		BreakingService.Client.StreakUpdated:Fire(player, 0, 0, 0, false)
	end
end

-- Is the player holding on a breakable they can actually break?
local function isActivelyBreaking(player: Player): boolean
	local state = playerBreaking[player] or globalBreaking[player]
	return state ~= nil and state.totalBreakTime ~= math.huge
end

-- Accumulate breaking time, reset the streak after StreakResetDelay seconds without breaking
local function updateStreaks(deltaTime: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local streak = playerStreaks[player]

		if isActivelyBreaking(player) then
			if not streak then
				streak = { activeTime = 0, idleTime = 0, isIdle = false, step = 0, blocks = 0 }
				playerStreaks[player] = streak
			end
			streak.activeTime += deltaTime
			streak.idleTime = 0
			if streak.isIdle then
				streak.isIdle = false
				fireStreakUpdated(player)
			end
		elseif streak then
			if not streak.isIdle then
				streak.isIdle = true
				fireStreakUpdated(player)
			end
			streak.idleTime += deltaTime
			if streak.idleTime > BreakingConfig.StreakResetDelay then
				playerStreaks[player] = nil
				fireStreakUpdated(player)
			end
		end
	end
end

-- Count a completed break; moves up one step once the next threshold is reached
local function onStreakBlockBroken(player: Player)
	local streak = playerStreaks[player]
	if not streak then return end

	streak.blocks += 1
	local nextStep = streak.step + 1
	if nextStep <= #BreakingConfig.StreakStepBonuses
		and streak.activeTime >= nextStep * BreakingConfig.StreakStepDuration then
		streak.step = nextStep
	end

	fireStreakUpdated(player)
end

--|| Public Functions ||--

-- Register a breakable object for a player
-- Called by spawner services (TreeService, etc.)
function BreakingService:RegisterBreakable(player: Player, breakableId: string, config: BreakableConfig)
	if not playerBreakables[player] then
		playerBreakables[player] = {}
	end

	local breakable: RuntimeBreakable = {
		id = breakableId,
		materialType = config.materialType,
		dropItem = config.dropItem,
		dropAmount = config.dropAmount or 1,
		position = config.position,
		part = config.part,
		customBreakTime = config.customBreakTime,
		onBroken = config.onBroken,
	}

	playerBreakables[player][breakableId] = breakable

	-- Notify client
	self.Client.BreakableRegistered:Fire(player, {
		id = breakableId,
		materialType = config.materialType,
		position = config.position,
	})
end

-- Unregister a breakable (without destroying it - used for cleanup)
function BreakingService:UnregisterBreakable(player: Player, breakableId: string)
	if not playerBreakables[player] then return end

	playerBreakables[player][breakableId] = nil

	-- Stop breaking if player was breaking this
	if playerBreaking[player] and playerBreaking[player].breakableId == breakableId then
		playerBreaking[player] = nil
	end

	-- Notify client
	self.Client.BreakableUnregistered:Fire(player, breakableId)
end

-- Start breaking a breakable
function BreakingService:StartBreaking(player: Player, breakableId: string): boolean
	-- Check per-player breakables first
	local breakables = playerBreakables[player]
	local breakable = breakables and breakables[breakableId]

	local isGlobal = false
	if not breakable then
		-- Check global breakables
		breakable = globalBreakables[breakableId]
		if not breakable then
			return false
		end
		isGlobal = true
	end

	-- Structures on a hidden canvas wait outside the Workspace (CanvasService)
	if breakable.part and not breakable.part:IsDescendantOf(workspace) then
		return false
	end

	-- Get tool config (returns bare hand config if no tool equipped)
	local toolConfig = getEquippedToolConfig(player)

	-- Calculate break time (infinite if tool can't break this material)
	local canBreak = canToolBreakMaterial(toolConfig, breakable.materialType)
	local breakTime
	if not canBreak then
		breakTime = math.huge
	else
		-- canBreakAll tools (DevPickaxe) count as the preferred tool on every material (Axe on Logs, Shovel on Dirt)
		local toolCategory = toolConfig.toolCategory
		if toolConfig.canBreakAll then
			local props = MaterialData.GetProperties(breakable.materialType)
			toolCategory = props and props.preferredToolCategory or toolCategory
		end
		breakTime = MaterialData.GetBreakTime(
			breakable.materialType,
			toolConfig.breakSpeed,
			toolCategory,
			breakable.customBreakTime
		)
	end
	breakTime *= 1 - getStreakBonus(player)

	local state = {
		breakableId = breakableId,
		startTime = tick(),
		totalBreakTime = breakTime,
		toolConfig = toolConfig,
	}

	if isGlobal then
		globalBreaking[player] = state
	else
		playerBreaking[player] = state
	end

	-- Notify client
	self.Client.BreakingStarted:Fire(player, breakableId)

	return true
end

-- Stop breaking
function BreakingService:StopBreaking(player: Player)
	local state = playerBreaking[player]
	if state then
		playerBreaking[player] = nil
		self.Client.BreakingStopped:Fire(player, state.breakableId)
		return
	end

	local globalState = globalBreaking[player]
	if globalState then
		globalBreaking[player] = nil
		self.Client.BreakingStopped:Fire(player, globalState.breakableId)
	end
end

-- Get all breakables for a player (for client initialization)
function BreakingService:GetBreakables(player: Player)
	return getBreakablesData(player)
end

-- Check if a breakable exists
function BreakingService:HasBreakable(player: Player, breakableId: string): boolean
	return playerBreakables[player] and playerBreakables[player][breakableId] ~= nil
end

--|| Global Breakable Functions ||--

function BreakingService:RegisterGlobalBreakable(breakableId: string, config: BreakableConfig)
	local breakable: RuntimeBreakable = {
		id = breakableId,
		materialType = config.materialType,
		dropItem = config.dropItem,
		dropAmount = config.dropAmount or 1,
		position = config.position,
		part = config.part,
		customBreakTime = config.customBreakTime,
		onBroken = config.onBroken,
	}

	globalBreakables[breakableId] = breakable
end

function BreakingService:UnregisterGlobalBreakable(breakableId: string)
	globalBreakables[breakableId] = nil

	for player, state in pairs(globalBreaking) do
		if state.breakableId == breakableId then
			globalBreaking[player] = nil
			self.Client.BreakingStopped:Fire(player, breakableId)
		end
	end
end

function BreakingService:HasGlobalBreakable(breakableId: string): boolean
	return globalBreakables[breakableId] ~= nil
end

function BreakingService:GetGlobalBreakables()
	local data = {}
	for id, breakable in pairs(globalBreakables) do
		data[id] = {
			materialType = breakable.materialType,
			position = breakable.position,
		}
	end
	return data
end

--|| Client Functions ||--

function BreakingService.Client:GetBreakables(player: Player)
	return self.Server:GetBreakables(player)
end

function BreakingService.Client:GetGlobalBreakables(player: Player)
	return self.Server:GetGlobalBreakables()
end

function BreakingService.Client:StartBreaking(player: Player, breakableId: string)
	return self.Server:StartBreaking(player, breakableId)
end

function BreakingService.Client:StopBreaking(player: Player)
	return self.Server:StopBreaking(player)
end

--|| Breaking Progress Loop ||--

local function updateBreakingProgress()
	local currentTime = tick()

	for player, state in pairs(playerBreaking) do
		-- Check if player is still valid
		if not player.Parent then
			playerBreaking[player] = nil
			continue
		end

		local breakables = playerBreakables[player]
		if not breakables then
			playerBreaking[player] = nil
			continue
		end

		-- Check if breakable still exists
		local breakable = breakables[state.breakableId]
		if not breakable then
			playerBreaking[player] = nil
			BreakingService.Client.BreakingStopped:Fire(player, state.breakableId)
			continue
		end

		-- Recalculate break time if tool changed
		local toolConfig = getEquippedToolConfig(player)
		local canBreak = canToolBreakMaterial(toolConfig, breakable.materialType)
		if not canBreak then
			state.totalBreakTime = math.huge
		end

		-- Calculate progress
		local elapsed = currentTime - state.startTime
		local progress = math.clamp(elapsed / state.totalBreakTime, 0, 1)

		-- Send progress update
		BreakingService.Client.BreakingProgress:Fire(player, state.breakableId, progress)

		-- Check if breaking complete
		if progress >= 1 then
			local breakableId = state.breakableId
			local dropItem = breakable.dropItem
			local dropAmount = breakable.dropAmount
			local position = breakable.position
			local part = breakable.part
			local onBroken = breakable.onBroken

			-- Remove from runtime
			breakables[breakableId] = nil

			-- Clear breaking state
			playerBreaking[player] = nil

			-- Destroy the part
			if part and part.Parent then
				part:Destroy()
			end

			-- Give item to player
			if dropItem and dropItem ~= "" then
				giveItemToPlayer(player, dropItem, dropAmount)
			end

			-- Every completed break wears the equipped tool
			InventoryService:WearEquippedTool(player)
			onStreakBlockBroken(player)

			-- Call custom callback if provided
			if onBroken then
				task.spawn(function()
					onBroken(player, breakableId)
				end)
			end

			-- Fire server-side event for spawner services
			BreakingService.BreakableDestroyed:Fire(player, breakableId, dropItem, position, dropAmount, false)

			-- Notify client
			BreakingService.Client.BreakableBroken:Fire(player, breakableId, dropItem, position)
		end
	end

	-- Global breaking progress
	for player, state in pairs(globalBreaking) do
		if not player.Parent then
			globalBreaking[player] = nil
			continue
		end

		local breakable = globalBreakables[state.breakableId]
		if not breakable then
			globalBreaking[player] = nil
			BreakingService.Client.BreakingStopped:Fire(player, state.breakableId)
			continue
		end

		local toolConfig = getEquippedToolConfig(player)
		local canBreakGlobal = canToolBreakMaterial(toolConfig, breakable.materialType)
		if not canBreakGlobal then
			state.totalBreakTime = math.huge
		end

		local elapsed = currentTime - state.startTime
		local progress = math.clamp(elapsed / state.totalBreakTime, 0, 1)

		BreakingService.Client.BreakingProgress:Fire(player, state.breakableId, progress)

		if progress >= 1 then
			local breakableId = state.breakableId
			local dropItem = breakable.dropItem
			local dropAmount = breakable.dropAmount
			local position = breakable.position
			local part = breakable.part
			local onBroken = breakable.onBroken

			-- Remove from global runtime
			globalBreakables[breakableId] = nil

			-- Clear this player's breaking state
			globalBreaking[player] = nil

			-- Stop all other players breaking this same block
			for otherPlayer, otherState in pairs(globalBreaking) do
				if otherState.breakableId == breakableId then
					globalBreaking[otherPlayer] = nil
					BreakingService.Client.BreakingStopped:Fire(otherPlayer, breakableId)
				end
			end

			-- Destroy the part
			if part and part.Parent then
				part:Destroy()
			end

			-- Give item to the player who finished
			if dropItem and dropItem ~= "" then
				giveItemToPlayer(player, dropItem, dropAmount)
			end

			InventoryService:WearEquippedTool(player)
			onStreakBlockBroken(player)

			if onBroken then
				task.spawn(function()
					onBroken(player, breakableId)
				end)
			end

			-- Fire server-side event
			BreakingService.BreakableDestroyed:Fire(player, breakableId, dropItem, position, dropAmount, true)

			-- Notify ALL clients
			for _, p in ipairs(Players:GetPlayers()) do
				BreakingService.Client.BreakableBroken:Fire(p, breakableId, dropItem, position)
			end
		end
	end
end

--|| Knit Lifecycle ||--

function BreakingService:KnitInit()
	-- Create server-side signal for spawner services
	self.BreakableDestroyed = Signal.new()
end

function BreakingService:KnitStart()
	InventoryService = Knit.GetService("InventoryService")

	-- Cleanup on player leave
	Players.PlayerRemoving:Connect(function(player)
		playerBreaking[player] = nil
		playerBreakables[player] = nil
		globalBreaking[player] = nil
		playerStreaks[player] = nil
	end)

	-- Start breaking progress loop (streak time first, so the frame a block finishes counts)
	RunService.Heartbeat:Connect(function(deltaTime)
		updateStreaks(deltaTime)
		updateBreakingProgress()
	end)
end

return BreakingService
