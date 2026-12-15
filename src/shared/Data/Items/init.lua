-- ItemData.lua
-- Central item data module

local Blocks = require(script.Blocks)
local Ores = require(script.Ores)
local Tools = require(script.Tools)
local Blueprints = require(script.Blueprints)
local Structures = require(script.Structures)
local Seeds = require(script.Seeds)
local Crops = require(script.Crops)
local MobDrops = require(script.MobDrops)
local Food = require(script.Food)

local ItemData = {}

-- Combine all item categories into one table
ItemData.Items = {}

-- Add all blocks
for itemName, itemConfig in pairs(Blocks) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all ores
for itemName, itemConfig in pairs(Ores) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all tools
for itemName, itemConfig in pairs(Tools) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all blueprints
for itemName, itemConfig in pairs(Blueprints) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all structures (completed blueprints)
for itemName, itemConfig in pairs(Structures) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all seeds
for itemName, itemConfig in pairs(Seeds) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all crops
for itemName, itemConfig in pairs(Crops) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all mob drops
for itemName, itemConfig in pairs(MobDrops) do
	ItemData.Items[itemName] = itemConfig
end

-- Add all food
for itemName, itemConfig in pairs(Food) do
	ItemData.Items[itemName] = itemConfig
end

--|| Helper Functions ||--

-- Get item configuration by name
function ItemData.GetItem(itemName: string)
	return ItemData.Items[itemName]
end

-- Check if an item is valid
function ItemData.IsValidItem(itemName: string): boolean
	return ItemData.Items[itemName] ~= nil
end

-- A tool below its maxDurability: it never stacks (nil durability = full)
function ItemData.IsWorn(itemName: string, durability: number?): boolean
	local itemConfig = ItemData.Items[itemName]
	return itemConfig ~= nil and itemConfig.maxDurability ~= nil
		and durability ~= nil and durability < itemConfig.maxDurability
end

-- Whether more of itemName (full durability) can go on this inventory stack
function ItemData.CanStackOnto(item, itemName: string): boolean
	local itemConfig = ItemData.Items[itemName]
	return itemConfig ~= nil and itemConfig.stackable == true
		and item.itemName == itemName and not ItemData.IsWorn(itemName, item.durability)
end

-- Get all items of a specific type
function ItemData.GetItemsByType(itemType: string): {any}
	local items = {}
	for itemName, itemConfig in pairs(ItemData.Items) do
		if itemConfig.type == itemType then
			items[itemName] = itemConfig
		end
	end
	return items
end

-- Search items by name (case insensitive)
function ItemData.SearchItems(query: string): {any}
	local results = {}
	local lowerQuery = string.lower(query)

	for itemName, itemConfig in pairs(ItemData.Items) do
		local displayName = string.lower(itemConfig.displayName or itemConfig.name)
		if string.find(displayName, lowerQuery, 1, true) then
			table.insert(results, itemConfig)
		end
	end

	return results
end

function ItemData.GetFuelsByTier(minTier: number): {any}
	local fuels = {}
	for _, itemConfig in pairs(ItemData.Items) do
		if itemConfig.fuelValue and itemConfig.fuelValue >= minTier then
			table.insert(fuels, itemConfig)
		end
	end
	-- Cheapest first, ties by name: CraftingService burns fuel in this same order
	table.sort(fuels, function(a, b)
		if a.fuelValue ~= b.fuelValue then
			return a.fuelValue < b.fuelValue
		end
		return a.name < b.name
	end)
	return fuels
end

return ItemData
