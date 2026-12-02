extends Node3D
class_name ObjectPool3D

## ObjectPool3D — Implementación genérica y reutilizable del patrón Object Pooling en Godot 4.7.
## Pre-instancia nodos 3D (partículas, estelas, proyectiles o anillos VFX) para evitar la sobrecarga
## de instanciación/eliminación (new / queue_free) y micro-tirones (GC/alloc) durante combates 2v2 a 60 FPS.

var pool_name: String = "GenericPool"
var max_size: int = 32
var auto_expand: bool = true

var _factory: Callable
var _available: Array[Node3D] = []
var _active: Array[Node3D] = []

# Métricas en vivo para verificación QA y defensa técnica
var total_created: int = 0
var total_acquires: int = 0
var total_reuses: int = 0
var peak_active: int = 0


func initialize(p_name: String, initial_size: int, factory_fn: Callable, p_max_size: int = 32, p_auto_expand: bool = true) -> void:
	pool_name = p_name
	name = "Pool_%s" % p_name
	_factory = factory_fn
	max_size = maxi(initial_size, p_max_size)
	auto_expand = p_auto_expand
	_available.clear()
	_active.clear()
	total_created = 0
	total_acquires = 0
	total_reuses = 0
	peak_active = 0

	for _i in range(maxi(initial_size, 0)):
		var item := _create_instance()
		if item:
			_deactivate_item(item)
			_available.append(item)


func _create_instance() -> Node3D:
	if not _factory.is_valid():
		return null
	var node := _factory.call() as Node3D
	if node == null:
		return null
	add_child(node)
	total_created += 1
	return node


func _deactivate_item(item: Node3D) -> void:
	if not is_instance_valid(item):
		return
	item.visible = false
	item.set_process(false)
	item.set_physics_process(false)
	item.position = Vector3(0.0, -900.0, 0.0)


func acquire() -> Node3D:
	total_acquires += 1
	var item: Node3D = null

	while not _available.is_empty():
		var candidate := _available.pop_back() as Node3D
		if is_instance_valid(candidate):
			item = candidate
			total_reuses += 1
			break

	if item == null:
		if auto_expand and (total_created < max_size):
			item = _create_instance()
		elif not _active.is_empty():
			# Reciclar la instancia activa más antigua si el pool llegó al límite máximo
			item = _active.pop_front() as Node3D
			total_reuses += 1

	if item == null:
		return null

	item.visible = true
	_active.append(item)
	peak_active = maxi(peak_active, _active.size())
	return item


func release(item: Node3D) -> void:
	if not is_instance_valid(item):
		return
	var idx := _active.find(item)
	if idx != -1:
		_active.remove_at(idx)
	_deactivate_item(item)
	if not (item in _available):
		_available.append(item)


func release_all() -> void:
	var copy := _active.duplicate()
	for item in copy:
		release(item as Node3D)


func get_active_items() -> Array[Node3D]:
	return _active


func get_metrics() -> Dictionary:
	return {
		"pool_name": pool_name,
		"capacity": total_created,
		"active": _active.size(),
		"available": _available.size(),
		"peak_active": peak_active,
		"total_acquires": total_acquires,
		"total_reuses": total_reuses,
	}
