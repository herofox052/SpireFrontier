extends RefCounted

# Source texels and destination rectangles in foot-local battle coordinates.
# All four sheets wind up in 0..2, strike on 3, recoil on 4 and settle on 5.
# Each crop includes its own transparent margin. Do not divide into equal cells:
# the hunter's hand and the factory's rear foot cross the first cell boundary.
static func frames(i):
	match i:
		5:
			# Pivot on the right rear foot while the leading foot rises and stomps.
			return [
				[Rect2(39, 7, 467, 473), Rect2(-225, -417, 421, 427)],
				[Rect2(530, 50, 482, 430), Rect2(-233, -381, 434, 387)],
				[Rect2(1037, 2, 492, 472), Rect2(-192, -437, 443, 425)],
				[Rect2(2, 544, 510, 467), Rect2(-260, -390, 459, 420)],
				[Rect2(535, 529, 476, 445), Rect2(-233, -413, 428, 401)],
				[Rect2(1040, 519, 485, 471), Rect2(-232, -421, 437, 424)]
			]
		6:
			# Spiked feet spread under recoil. The flash projects past the front leg.
			return [
				[Rect2(41, 8, 455, 470), Rect2(-220, -416, 407, 421)],
				[Rect2(527, 12, 494, 466), Rect2(-271, -405, 435, 411)],
				[Rect2(1030, 11, 499, 467), Rect2(-282, -416, 449, 420)],
				[Rect2(0, 537, 530, 452), Rect2(-309, -393, 472, 403)],
				[Rect2(533, 518, 488, 479), Rect2(-241, -415, 428, 420)],
				[Rect2(1072, 517, 461, 479), Rect2(-217, -420, 410, 426)]
			]
		8:
			# Keep the rear heel planted while the banner folds into the bow.
			return [
				[Rect2(47, 3, 443, 483), Rect2(-212, -427, 394, 429)],
				[Rect2(524, 34, 472, 447), Rect2(-249, -403, 427, 404)],
				[Rect2(1026, 25, 495, 465), Rect2(-277, -408, 446, 419)],
				[Rect2(0, 525, 519, 472), Rect2(-298, -416, 467, 424)],
				[Rect2(521, 603, 502, 376), Rect2(-295, -340, 461, 346)],
				[Rect2(1036, 517, 462, 478), Rect2(-250, -426, 416, 430)]
			]
		11:
			# Track the lit arch while the wings roll up and the ports open.
			return [
				[Rect2(39, 11, 465, 471), Rect2(-224, -430, 435, 440)],
				[Rect2(534, 16, 477, 465), Rect2(-203, -446, 445, 433)],
				[Rect2(1028, 12, 500, 486), Rect2(-210, -462, 476, 462)],
				[Rect2(0, 526, 508, 452), Rect2(-216, -424, 483, 429)],
				[Rect2(517, 527, 482, 470), Rect2(-211, -430, 456, 445)],
				[Rect2(1034, 524, 469, 470), Rect2(-230, -428, 441, 442)]
			]
	return []
