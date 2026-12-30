extends RefCounted
# Only used in loopback tests. Clone the stage so the original roster stays intact.
static func setup(node):
	var trials=node.mission.trials.duplicate(true)
	var team=trials[0].enemies
	team.count=int(OS.get_environment("AF_LOAD13"))
	team.weapons=[]
	team.opposing_gates=[]
	for i in team.count:
		team.weapons.append("ARC")
		team.opposing_gates.append(i%5)
	return trials
