extends RefCounted

const Patrol := preload("res://factory/patrol.gd")
const DRONE := Patrol.Kind.DRONE
const BOX := Patrol.Kind.BOX

# Closed circuits in layout.json coordinates. The first two use the scene's existing units.
const BASE := [
	# North-west, past the parts store.
	[DRONE, [Vector2(310,293), Vector2(388,293), Vector2(408,318), Vector2(455,318),
		Vector2(477,290), Vector2(565,290), Vector2(565,320), Vector2(310,320)]],
	# South-east, below shipping.
	[BOX, [Vector2(990,761), Vector2(1145,761), Vector2(1145,794), Vector2(990,794)]],
	# West, across the tool-room junction.
	[BOX, [Vector2(265,335), Vector2(298,335), Vector2(298,626), Vector2(265,626)]],
	# North, below the archive.
	[DRONE, [Vector2(597,248), Vector2(768,248), Vector2(789,266), Vector2(962,266),
		Vector2(962,281), Vector2(597,281)]],
	# Central aisle between the two test areas.
	[BOX, [Vector2(506,465), Vector2(610,465), Vector2(621,497), Vector2(656,497),
		Vector2(668,465), Vector2(827,465), Vector2(827,499), Vector2(506,499)]],
	# East, past the exit junction.
	[DRONE, [Vector2(1196,451), Vector2(1228,451), Vector2(1228,550), Vector2(1212,574),
		Vector2(1212,620), Vector2(1228,643), Vector2(1228,735), Vector2(1196,735)]],
	# South, across the returns warehouse.
	[DRONE, [Vector2(373,742), Vector2(606,742), Vector2(624,771), Vector2(673,771),
		Vector2(694,742), Vector2(800,742), Vector2(800,776), Vector2(373,776)]],
]

# The final two posts open at 90 and 100.
const EXTRA := [
	[BOX, [Vector2(317,538), Vector2(317,505), Vector2(339,505), Vector2(351,520),
		Vector2(400,520), Vector2(421,505), Vector2(460,505), Vector2(460,538)]],
	[DRONE, [Vector2(1062,287), Vector2(1227,287), Vector2(1227,319), Vector2(1062,319)]],
	[BOX, [Vector2(891,523), Vector2(1019,523), Vector2(1019,488), Vector2(1050,488),
		Vector2(1050,557), Vector2(1013,557), Vector2(1009,526), Vector2(976,526),
		Vector2(969,557), Vector2(891,557)]],
	[DRONE, [Vector2(405,538), Vector2(405,505), Vector2(459,505), Vector2(459,538)]],
	[BOX, [Vector2(695,742), Vector2(800,742), Vector2(800,776), Vector2(695,776)]],
]

static func posts(floor_plan: Node2D) -> Array:
	var routes := []
	for spec in BASE + EXTRA:
		var points := PackedVector2Array()
		var circuits: Array = floor_plan.active_plan.get("circuits",[])
		var circuit: Array = spec[1]
		if not circuits.is_empty():
			circuit = circuits[routes.size() % circuits.size()]
			if routes.size() >= circuits.size():
				# Legacy plans may have fewer aisles. Start at the opposite end.
				circuit = circuit.slice(2) + circuit.slice(0,2)
		for point: Vector2 in circuit:
			points.append(floor_plan.world(point.x, point.y))
		routes.append({"kind": spec[0], "points": points})
	return routes
