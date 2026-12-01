--[=[
	Client BaseMob - visuals of one mob, created by MobController for each mob model
	streamed to this client (CollectionService tag MobConfig.MobTag).
	Plays the Idle / Walk / Run animation matching the server's MoveState attribute,
	always through the Animation package (Shared.AnimationDataFolder.Mobs).

	Fighting system visuals (CombatConfig):
	  - SetAimed(bool): outline Highlight (same look as the breaking preview) while
	    CombatController aims at the mob with a sword
	  - Health attribute going down: red flash on the same Highlight
	  - Health bar billboard above the mob while it is hurt or aimed
	  - Dead attribute: Death animation (rolls onto its side), held on its "Landed"
	    keyframe with a smoke puff, then the body fades out before the server removes it
	Override in subclasses for mob-specific visuals (sounds, particles...).
]=]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Animation = require(ReplicatedStorage.Packages.Animation)
local MobConfig = require(ReplicatedStorage.Shared.Config.MobConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local ATTRIBUTES = MobConfig.Attributes
local LANDED_KEYFRAME = "Landed" -- Death animation keyframe where the body hits the ground
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local BaseMob = {}
BaseMob.__index = BaseMob

function BaseMob.new(model: Model, data)
	local self = setmetatable({}, BaseMob)
	self.Model = model
	self.Data = data
	self.MoveState = nil
	self.Connections = {}
	self.IsDead = false
	self.Aimed = false
	self.Flashing = false
	self.Highlight = nil
	self.FlashTween = nil
	self.HealthBar = nil
	self.MaxHealth = model:GetAttribute(ATTRIBUTES.MaxHealth) or data.maxHealth or 1
	self.Health = model:GetAttribute(ATTRIBUTES.Health) or self.MaxHealth

	table.insert(self.Connections, model:GetAttributeChangedSignal(ATTRIBUTES.MoveState):Connect(function()
		self:SetMoveState(model:GetAttribute(ATTRIBUTES.MoveState))
	end))
	table.insert(self.Connections, model:GetAttributeChangedSignal(ATTRIBUTES.Health):Connect(function()
		self:_OnHealthChanged(model:GetAttribute(ATTRIBUTES.Health) or 0)
	end))
	table.insert(self.Connections, model:GetAttributeChangedSignal(ATTRIBUTES.Dead):Connect(function()
		if model:GetAttribute(ATTRIBUTES.Dead) then
			self:PlayDeath()
		end
	end))

	if model:GetAttribute(ATTRIBUTES.Dead) then
		self:PlayDeath()
	else
		-- Loaded now, so the first death doesn't wait for the animation download
		local deathAnimation = data.animations and data.animations.Death
		if deathAnimation then
			Animation:PreloadAnimation(deathAnimation, model)
		end
		self:SetMoveState(model:GetAttribute(ATTRIBUTES.MoveState) or "Idle")
		self:_UpdateHealthBar()
	end

	return self
end

--|| Movement animations ||--

function BaseMob:SetMoveState(state: string?)
	if self.IsDead or not state or state == self.MoveState then return end
	local animations = self.Data.animations or {}

	local previous = self.MoveState and animations[self.MoveState]
	if previous then
		Animation:StopAnim(previous, self.Model)
	end

	self.MoveState = state
	local animationName = animations[state]
	if animationName then
		Animation:PlayAnim(animationName, self.Model)
	end
end

--|| Aim / hit highlight ||--

-- One Highlight per mob, only while needed (Roblox renders a limited number of Highlights)
function BaseMob:_UpdateHighlight()
	if not self.Aimed and not self.Flashing then
		if self.Highlight then
			self.Highlight:Destroy()
			self.Highlight = nil
		end
		return
	end

	if not self.Highlight then
		local highlight = Instance.new("Highlight")
		highlight.Name = "CombatHighlight"
		highlight.FillColor = CombatConfig.HitColor
		highlight.FillTransparency = 1
		highlight.OutlineColor = CombatConfig.AimOutlineColor
		highlight.Adornee = self.Model
		highlight.Parent = self.Model
		self.Highlight = highlight
	end
	self.Highlight.OutlineTransparency = self.Aimed and CombatConfig.AimOutlineTransparency or 1
end

function BaseMob:SetAimed(aimed: boolean)
	aimed = aimed and not self.IsDead
	if self.Aimed == aimed then return end
	self.Aimed = aimed
	self:_UpdateHighlight()
	self:_UpdateHealthBar()
end

function BaseMob:FlashHit()
	if self.FlashTween then
		self.FlashTween:Cancel()
	end
	self.Flashing = true
	self:_UpdateHighlight()

	local highlight = self.Highlight
	highlight.FillTransparency = CombatConfig.HitFillTransparency
	local tween = TweenService:Create(highlight, TweenInfo.new(CombatConfig.HitFlashDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		FillTransparency = 1,
	})
	self.FlashTween = tween
	tween.Completed:Connect(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed and self.FlashTween == tween then
			self.FlashTween = nil
			self.Flashing = false
			self:_UpdateHighlight()
		end
	end)
	tween:Play()
end

--|| Health bar ||--

function BaseMob:_CreateHealthBar()
	local root = self.Model.PrimaryPart
	if not root then return end

	-- Above the top of the (standing) model
	local boxCFrame, boxSize = self.Model:GetBoundingBox()
	local height = boxCFrame.Position.Y + boxSize.Y / 2 - root.Position.Y + CombatConfig.HealthBarOffset

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthBar"
	billboard.Size = CombatConfig.HealthBarSize
	billboard.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	billboard.MaxDistance = CombatConfig.HealthBarMaxDistance
	billboard.AlwaysOnTop = true
	billboard.Adornee = root

	local background = Instance.new("Frame")
	background.Name = "Background"
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = CombatConfig.HealthBarBackgroundColor
	background.BorderSizePixel = 0
	background.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = background

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.new(0, 2, 0.5, 0)
	fill.BorderSizePixel = 0
	fill.Parent = background
	corner:Clone().Parent = fill

	-- In PlayerGui like the game's other billboards (adorned to the mob)
	billboard.ResetOnSpawn = false
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.HealthBar = billboard
end

function BaseMob:_UpdateHealthBar()
	local visible = not self.IsDead and (self.Aimed or self.Health < self.MaxHealth)
	if not visible then
		if self.HealthBar then
			self.HealthBar.Enabled = false
		end
		return
	end

	if not self.HealthBar then
		self:_CreateHealthBar()
		if not self.HealthBar then return end
	end
	self.HealthBar.Enabled = true

	local ratio = math.clamp(self.Health / self.MaxHealth, 0, 1)
	local fill = self.HealthBar.Background.Fill
	fill.Size = UDim2.new(ratio, -4 * ratio, 1, -4)
	fill.BackgroundColor3 = CombatConfig.HealthBarLowColor:Lerp(CombatConfig.HealthBarColor, ratio)
end

function BaseMob:_OnHealthChanged(health: number)
	local hurt = health < self.Health
	self.Health = health
	if hurt then
		self:FlashHit()
	end
	self:_UpdateHealthBar()
end

--|| Death ||--

-- Death animation, held on its "Landed" keyframe (smoke there), then the body fades out
function BaseMob:PlayDeath()
	if self.IsDead then return end
	self.IsDead = true
	self:SetAimed(false)
	self:_UpdateHealthBar()

	local animations = self.Data.animations or {}
	local moving = self.MoveState and animations[self.MoveState]
	if moving then
		Animation:StopAnim(moving, self.Model)
	end

	local animation = animations.Death and Animation:PlayAnim(animations.Death, self.Model)
	local track = animation and animation.animationTrack
	if track then
		-- The Animation package has no pause: freeze its track on the last pose
		table.insert(self.Connections, track.KeyframeReached:Connect(function(keyframeName)
			if keyframeName == LANDED_KEYFRAME then
				track:AdjustSpeed(0)
				self:_PlayDeathSmoke()
			end
		end))
	end

	task.delay(CombatConfig.DeathFadeDelay, function()
		self:_FadeOut()
	end)
end

function BaseMob:_PlayDeathSmoke()
	local model = self.Model
	if not model.Parent then return end
	local collide = model:FindFirstChild("CollidePart")
	local root = model.PrimaryPart
	if not root then return end

	-- Flat emitter on the ground under the body, as wide as the mob's footprint
	local groundY = collide and collide.Position.Y - collide.Size.Y / 2 or root.Position.Y
	local _, boxSize = model:GetBoundingBox()
	local footprint = math.max(boxSize.X, boxSize.Z)

	local part = Instance.new("Part")
	part.Name = "DeathSmoke"
	part.Size = Vector3.new(footprint, 0.2, footprint)
	part.CFrame = CFrame.new(root.Position.X, groundY + 0.1, root.Position.Z)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE_TEXTURE
	emitter.Color = ColorSequence.new(CombatConfig.DeathSmokeColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 2.6),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Drag = 3
	emitter.Acceleration = Vector3.new(0, 1.5, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Rate = 0
	emitter.Parent = part
	emitter:Emit(CombatConfig.DeathSmokeCount)

	task.delay(1.5, function()
		part:Destroy()
	end)
end

function BaseMob:_FadeOut()
	if not self.Model.Parent then return end
	local tweenInfo = TweenInfo.new(CombatConfig.DeathFadeDuration)
	for _, part in ipairs(self.Model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			TweenService:Create(part, tweenInfo, { LocalTransparencyModifier = 1 }):Play()
		end
	end
end

function BaseMob:Destroy()
	for _, connection in ipairs(self.Connections) do
		connection:Disconnect()
	end
	self.Connections = {}
	if self.FlashTween then
		self.FlashTween:Cancel()
		self.FlashTween = nil
	end
	if self.Highlight then
		self.Highlight:Destroy()
		self.Highlight = nil
	end
	if self.HealthBar then
		self.HealthBar:Destroy()
		self.HealthBar = nil
	end
	-- Also covers a model already streamed out (its full name changed)
	Animation:CleanupInstanceAnimations(self.Model)
end

return BaseMob
