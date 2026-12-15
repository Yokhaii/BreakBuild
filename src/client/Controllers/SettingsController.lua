--[[
	SettingsController.lua
	Opens and closes the Settings frame (CurrentFrame "Settings") from its TopBarPlus
	icon in the Roblox top bar. The icon stays selected while the frame is open, and is
	deselected when the frame closes any other way (close button, dark overlay, another frame).
	The settings themselves live in their own controllers (sound: SoundController).
]]

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- Knit packages
local Knit = require(ReplicatedStorage.Packages.Knit)

-- Rodux
local Client = StarterPlayer.StarterPlayerScripts.Client
local Store = require(Client.Rodux.Store)
local UIActions = require(Client.Rodux.Actions.UIActions)

-- SettingsController
local SettingsController = Knit.CreateController({
	Name = "SettingsController",
})

-- Constants
local FRAME_NAME = "Settings"
local ICON_IMAGE = "rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"
local ICON_CAPTION = "Settings"

-- Private variables
local InventoryController
local settingsIcon

--|| Public Functions ||--

function SettingsController:OpenSettings()
	if Store:getState().InventoryReducer.BackpackOpen then
		InventoryController:CloseBackpack()
	end
	Store:dispatch(UIActions.setCurrentFrame(FRAME_NAME))
end

function SettingsController:CloseSettings()
	if Store:getState().UIReducer.CurrentFrame == FRAME_NAME then
		Store:dispatch(UIActions.setCurrentFrame("HUD"))
	end
end

function SettingsController:IsSettingsOpen(): boolean
	return Store:getState().UIReducer.CurrentFrame == FRAME_NAME
end

--|| Initialization ||--

function SettingsController:KnitStart()
	InventoryController = Knit.GetController("InventoryController")

	-- Required here, not at the top: TopBarPlus yields while loading, and the Preloader
	-- starts Knit without waiting for controller modules that yield (CreateController would error)
	local Icon = require(ReplicatedStorage.Shared.TopBarPlus.Icon)

	settingsIcon = Icon.new()
		:setName("Settings")
		:setImage(ICON_IMAGE)
		:setCaption(ICON_CAPTION)
		:bindEvent("selected", function()
			self:OpenSettings()
		end)
		:bindEvent("deselected", function()
			self:CloseSettings()
		end)

	-- Keep the icon in step with the frame
	Store.changed:connect(function(newState, oldState)
		local isOpen = newState.UIReducer.CurrentFrame == FRAME_NAME
		if isOpen == (oldState.UIReducer.CurrentFrame == FRAME_NAME) then return end

		if isOpen and not settingsIcon.isSelected then
			settingsIcon:select()
		elseif not isOpen and settingsIcon.isSelected then
			settingsIcon:deselect()
		end
	end)
end

return SettingsController
