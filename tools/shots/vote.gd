extends RefCounted
static func setup(inst, tree) -> void:
	var mc = inst.get_node("MatchController")
	mc._machine.start()
	mc._machine.transition(Phase.Id.VOTING)
	var net = tree.root.get_node("Net")
	net.roster = {1: "Sardor", 2: "Alice", 3: "Bram", 4: "Cora", 5: "Dmitri"}
	inst.get_node("DayOps")._voting_open_rpc([1, 2, 3, 4, 5])
	inst.get_node("DayOps")._vote_acked_rpc(3)
	inst.get_node("RoleDirector")._receive_role(Roles.Id.DETECTIVE, [])
	inst.get_node("PublicChat")._deliver(2, "I think Bram is lying!")
	inst.get_node("PublicChat")._deliver(3, "No way, it was Cora")
	inst.get_node("DayChatPanel/Panel").visible = true
