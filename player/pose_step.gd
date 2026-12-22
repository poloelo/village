class_name PoseStep
extends SkeletonModifier3D
## Une étape de calcul glissée entre deux modificateurs du squelette.

var step: Callable


static func make(title: String, what: Callable) -> PoseStep:
	var made := PoseStep.new()
	made.name = title
	made.step = what
	return made


func _process_modification_with_delta(delta: float) -> void:
	step.call(delta)
