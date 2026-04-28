extends Control

@onready var _particles: GPUParticles2D = $AmbientParticles
@onready var _particle_material: ParticleProcessMaterial = _particles.process_material as ParticleProcessMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_particles.local_coords = false
	_particles.emitting = true
	_sync_particle_bounds()
	resized.connect(_sync_particle_bounds)


func _sync_particle_bounds() -> void:
	if _particles == null or _particle_material == null:
		return
	var rect_size := size
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		rect_size = get_viewport_rect().size
	_particles.position = rect_size * 0.5
	_particles.visibility_rect = Rect2(-rect_size * 0.5, rect_size)
	_particle_material.emission_box_extents = Vector3(maxf(rect_size.x * 0.5, 8.0), maxf(rect_size.y * 0.5, 8.0), 1.0)
