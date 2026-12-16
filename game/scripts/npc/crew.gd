extends "res://scripts/npc/npc.gd"
## A crewmate with a daily job (see UpgradesDB.JOBS, keyed by npc_id).


func get_lines(_player: Node3D) -> Array:
	if not UpgradesDB.JOBS.has(npc_id):
		return lines
	var data: Dictionary = UpgradesDB.JOBS[npc_id]
	var j := Progress.job(npc_id)
	var chat: Array = preload("res://scripts/npc/voyage_lines.gd").chat(get_tree().get_first_node_in_group("deck_jobs"), npc_id)
	match j.state:
		"none":
			if not Progress.job_offered(npc_id):
				return chat if not chat.is_empty() else ["Let's give Wren a hand first."]
			Progress.start_job(npc_id)
			return chat + data.offer
		"active":
			if data.type == "repair" and Progress.job_points_left(npc_id) <= 0:
				Progress.complete_job(npc_id)
				return chat + data.done
			return chat if not chat.is_empty() else [data.waiting]
		"ready":
			Progress.complete_job(npc_id)
			return chat + data.done
	return chat if not chat.is_empty() else [data.after]
