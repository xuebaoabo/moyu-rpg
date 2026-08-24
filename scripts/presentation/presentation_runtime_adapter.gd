class_name PresentationRuntimeAdapter
extends RefCounted


func set_target_presentation_fps(target_fps: int) -> bool:
	Engine.max_fps = target_fps
	return Engine.max_fps == target_fps
