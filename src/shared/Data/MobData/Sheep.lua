return {
	displayName = "Sheep",
	modelPath = "ReplicatedStorage.Assets.Mobs.Sheep",
	class = "Sheep",
	hostility = "Passive",
	habitat = "Ground",
	maxHealth = 8,
	walkSpeed = 3.7,
	runSpeed = 10,
	jumpHeight = 4.5,
	animations = {
		Idle = "Sheep_Idle",
		Walk = "Sheep_Walk",
		Run = "Sheep_Run",
		Death = "Sheep_Death", -- Played once on death (rolls onto its side), holds the last pose
	},
	drops = {
		{ itemName = "Wool", quantity = { 1, 2 } },
		{ itemName = "SheepMeat", quantity = 1 },
	},
	defaultBehavior = "Patrolling",
	patrol = {
		radius = 100,
		waitTime = { 3, 9 },
	},
	flee = {
		distance = 30,
		duration = 6,
	},
}
