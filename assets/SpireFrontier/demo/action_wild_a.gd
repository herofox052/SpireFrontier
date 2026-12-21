extends RefCounted

# Six keys per actor, with impact at index 3. Source pixels and local draw
# bounds are independent. Local y=0 is the ground, not the atlas cell edge.
const ACTIONS = {
	# Deer. The rear hooves take the weight before the headlong leap.
	0: [
		[Rect2(54,10,442,494), Rect2(-201,-412,385,420)],
		[Rect2(624,2,376,501), Rect2(-110,-453,345,461)],
		[Rect2(1000,134,502,362), Rect2(-230,-344,493,354)],
		[Rect2(2,654,545,315), Rect2(-399,-344,613,353)],
		[Rect2(550,519,407,484), Rect2(-262,-432,382,446)],
		[Rect2(1065,519,455,487), Rect2(-220,-422,407,433)]
	],
	# Pallbearer. The braced hand stays planted through the wind-up.
	2: [
		[Rect2(7,43,502,447), Rect2(-231,-410,459,424)],
		[Rect2(524,14,494,477), Rect2(-223,-429,449,444)],
		[Rect2(1033,8,495,480), Rect2(-225,-435,451,449)],
		[Rect2(4,538,506,462), Rect2(-356,-424,525,437)],
		[Rect2(514,565,508,433), Rect2(-273,-384,484,396)],
		[Rect2(1033,536,499,469), Rect2(-230,-415,458,429)]
	],
	# Star city. Keep the star core level until the cannon kicks back.
	3: [
		[Rect2(58,8,433,467), Rect2(-207,-429,404,437)],
		[Rect2(545,5,447,471), Rect2(-226,-437,422,445)],
		[Rect2(1028,4,485,465), Rect2(-246,-438,455,442)],
		[Rect2(0,519,519,470), Rect2(-306,-433,496,445)],
		[Rect2(543,515,469,478), Rect2(-242,-419,431,448)],
		[Rect2(1063,517,451,463), Rect2(-215,-426,421,435)]
	],
	# Hive. The mandibles close at full reach, before the legs land.
	4: [
		[Rect2(28,47,466,423), Rect2(-225,-404,451,414)],
		[Rect2(524,92,488,372), Rect2(-242,-349,482,364)],
		[Rect2(1055,45,475,427), Rect2(-224,-403,467,418)],
		[Rect2(3,594,509,356), Rect2(-388,-376,556,368)],
		[Rect2(523,600,491,366), Rect2(-312,-333,490,345)],
		[Rect2(1050,554,477,411), Rect2(-239,-391,464,406)]
	]
}

static func frames(i: int) -> Array:
	return ACTIONS.get(i, [])
