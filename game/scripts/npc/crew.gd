extends "res://scripts/npc/npc.gd"
## A crewmate with a daily job (see UpgradesDB.JOBS, keyed by npc_id).


func get_lines(_player: Node3D) -> Array:
	if not UpgradesDB.JOBS.has(npc_id):
		return lines
	var data: Dictionary = UpgradesDB.JOBS[npc_id]
	var j := Progress.job(npc_id)
	match j.state:
		"none":
			Progress.start_job(npc_id)
			return data.offer
		"active":
			if data.type == "repair" and Progress.job_points_left(npc_id) <= 0:
				Progress.complete_job(npc_id)
				return data.done
			return [data.waiting]
		"ready":
			Progress.complete_job(npc_id)
			return data.done
	return [data.after]
