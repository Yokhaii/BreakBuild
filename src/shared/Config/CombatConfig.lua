--[[
	CombatConfig.lua
	Fighting system tuning (see .claude/combat-system-instructions.md)
	No hitboxes: the player aims a mob with the mouse and clicks, holding a sword.
]]

return {
	-- Attack
	AttackRange = 20, -- Studs from the character to the aimed point on the mob
	ServerRangeTolerance = 6, -- Extra studs the server allows (it measures to the mob's center)
	BaseAttackCooldown = 0.5, -- Seconds between two swings at attackSpeed 1 (cooldown = base / attackSpeed)
	ServerCooldownTolerance = 0.1, -- Seconds of latency the server forgives on the cooldown

	-- Knockback (every hit, including the killing one)
	KnockbackSpeed = 18, -- Studs/s pushed away from the attacker
	KnockbackUpSpeed = 12, -- Studs/s upward pop
	KnockbackDuration = 0.3, -- Seconds the push overrides the mob's own movement

	-- Aim highlight (same look as the breaking preview on blocks)
	AimOutlineColor = Color3.new(0, 0, 0),
	AimOutlineTransparency = 0.7,

	-- Hit flash
	HitColor = Color3.fromRGB(255, 60, 60),
	HitFillTransparency = 0.45,
	HitFlashDuration = 0.35, -- Seconds to fade back

	-- Health bar (billboard above the mob, shown while hurt or aimed)
	HealthBarSize = UDim2.fromOffset(70, 9),
	HealthBarOffset = 1.2, -- Studs above the top of the model
	HealthBarColor = Color3.fromRGB(90, 220, 90),
	HealthBarLowColor = Color3.fromRGB(230, 70, 60),
	HealthBarBackgroundColor = Color3.fromRGB(25, 22, 30),
	HealthBarMaxDistance = 60,

	-- Death (the <Mob>_Death animation rolls the mob onto its side)
	DeathDespawnDelay = 2.3, -- Seconds the body stays before the server removes it
	DeathFadeDelay = 1.6, -- Seconds after death before the client fades the body out
	DeathFadeDuration = 0.5,
	DeathSmokeCount = 14, -- Smoke particles when the body hits the ground
	DeathSmokeColor = Color3.fromRGB(220, 215, 205),
}
