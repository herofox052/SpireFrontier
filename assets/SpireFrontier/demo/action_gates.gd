extends RefCounted

# [atlas region, actor-local bounds]. The fourth image is the contact pose.
const ACTIONS = {
	# The queen braces her brood, then snaps her lower wing down.
	12: [
		[Rect2(18,5,480,482), Rect2(-208,-420,415,417)],
		[Rect2(540,80,456,409), Rect2(-208,-367,410,368)],
		[Rect2(1030,2,504,486), Rect2(-218,-423,438,423)],
		[Rect2(0,520,513,479), Rect2(-290,-438,467,436)],
		[Rect2(514,585,505,414), Rect2(-283,-373,455,373)],
		[Rect2(1035,519,495,480), Rect2(-213,-421,431,418)]
	],
	# The swordsman steps on frame 2, lunges, then drags the edge low.
	13: [
		[Rect2(39,32,450,479), Rect2(-179,-401,376,400)],
		[Rect2(541,50,469,458), Rect2(-209,-389,399,389)],
		[Rect2(1046,53,483,471), Rect2(-220,-397,406,396)],
		[Rect2(2,579,505,375), Rect2(-403,-418,568,422)],
		[Rect2(518,578,503,380), Rect2(-395,-403,543,410)],
		[Rect2(1076,543,441,440), Rect2(-177,-392,395,394)]
	],
	# The tower keeps its forward foot planted through the stamp impact.
	14: [
		[Rect2(6,47,501,421), Rect2(-312,-435,516,434)],
		[Rect2(523,39,472,429), Rect2(-268,-443,486,442)],
		[Rect2(1034,1,483,467), Rect2(-272,-482,497,481)],
		[Rect2(5,550,506,429), Rect2(-332,-442,521,442)],
		[Rect2(520,606,495,373), Rect2(-328,-385,510,384)],
		[Rect2(1026,540,504,439), Rect2(-286,-453,519,452)]
	],
	# The wanderer anchors the back heel. His cape crosses the column gutter on frame 3.
	15: [
		[Rect2(91,26,412,451), Rect2(-216,-424,390,427)],
		[Rect2(568,69,426,408), Rect2(-249,-384,403,386)],
		[Rect2(1029,20,492,458), Rect2(-337,-429,465,433)],
		[Rect2(1,585,553,395), Rect2(-437,-384,542,387)],
		[Rect2(558,567,457,422), Rect2(-360,-393,437,403)],
		[Rect2(1080,533,453,450), Rect2(-240,-426,429,426)]
	]
}

static func frames(i: int) -> Array:
	return ACTIONS.get(i, [])
