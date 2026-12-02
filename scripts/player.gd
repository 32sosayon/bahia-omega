class_name Player
extends CharacterBody3D
## Third-person GTA 6 / San Andreas Player with real 3D GPU-skinned GTA SA peds (27 skins),
## bone-attached 3D GTA SA weapons, over-the-shoulder aim zoom, crouch/roll, social greet/taunt,
## Grove Street homie recruitment, and vehicle driving.

const PedAnimatorScript := preload("res://scripts/ped_animator.gd")
const VoxelProfile := preload("res://scripts/kit/voxel_profile.gd")
const VoxelSkinAtlas := preload("res://scripts/kit/voxel_skin_atlas.gd")
const VoxelAvatar := preload("res://scripts/kit/voxel_avatar.gd")
const ElytraFlight := preload("res://scripts/kit/elytra_flight.gd")

const SLOTS := ["Bate", "Katana", "Colt 45", "Micro Uzi", "Escopeta", "AK-47", "Granada", "RPG", "Bloque"]
const WEAPON_DEFS := [
	{"name": "BATE",        "model": "bat",       "dmg": 34.0, "rate": 0.30, "range": 3.2,  "auto": false, "melee": true,  "sfx": "melee"},
	{"name": "KATANA",      "model": "katana",    "dmg": 58.0, "rate": 0.25, "range": 3.8,  "auto": false, "melee": true,  "sfx": "melee"},
	{"name": "COLT .45",    "model": "colt45",    "dmg": 32.0, "rate": 0.22, "range": 110.0,"auto": false, "melee": false, "sfx": "pistol"},
	{"name": "MICRO UZI",   "model": "micro_uzi", "dmg": 20.0, "rate": 0.09, "range": 85.0, "auto": true,  "melee": false, "sfx": "smg"},
	{"name": "ESCOPETA",    "model": "chromegun", "dmg": 24.0, "rate": 0.65, "range": 48.0, "auto": false, "melee": false, "sfx": "shotgun", "pellets": 6},
	{"name": "AK-47",       "model": "ak47",      "dmg": 36.0, "rate": 0.11, "range": 130.0,"auto": true,  "melee": false, "sfx": "rifle"},
	{"name": "GRANADA",     "model": "",          "dmg": 120.0,"rate": 0.85, "range": 35.0, "auto": false, "melee": false, "sfx": "melee",   "grenade": true},
	{"name": "RPG",         "model": "rocketla",  "dmg": 220.0,"rate": 1.15, "range": 160.0,"auto": false, "melee": false, "sfx": "explosion","rocket": true},
	{"name": "BLOQUES", "model": "",          "dmg": 25.0, "rate": 0.20, "range": 9.0,  "auto": false, "melee": true,  "sfx": "melee",   "block": true}
]
const DEFAULT_SKINS := [
	"fam1", "fam2", "fam3", "bmyri", "wmybmx", "ballas1", "ballas2", "ballas3",
	"lsv1", "lsv2", "lsv3", "vla1", "vla2", "vla3", "triada", "triadb",
	"lapd1", "sfpd1", "csher", "omyst", "bfyri", "hfyst", "bmydj", "wmyst", "hmyst", "bmycr", "sbmyst"
]

var game: Node
var world
var assets: SAAssets
var cam: Camera3D
const SurvivalInventory := preload("res://scripts/kit/voxel_inventory.gd")
var _boom_length := -1.0
var _boom_shape := SphereShape3D.new()
var body_root: Node3D
var ped_holder: Node3D
var animator: RefCounted
var weapon_attach: BoneAttachment3D
var weapon_mesh_node: MeshInstance3D
var muzzle_light: OmniLight3D
var outline: MeshInstance3D
var _mine_at: Variant = null
var _mine_blows := 0
var _mining_status := ""
var _recipe_until := 0
var _pending_voxel_place := false

var skins: Array[String] = []
var skin_idx: int = 0
var yaw: float = 0.0
var pitch: float = -0.18
var cam_dist: float = 4.6
var cam_mode: int = 0       # 0 = GTA 6 Dynamic, 1 = Close Shoulder, 2 = First Person
var first_person: bool = false
var fly: bool = false
var elytra := ElytraFlight.new()
var _elytra_mesh: MeshInstance3D
var _voxel_actor: Node3D
var _voxel_mode := false
var _voxel_skin := 0
var crouching: bool = false
var aiming: bool = false
var slot: int = 2           # Start with Colt .45 ready
var cd: float = 0.0
var look_idle: float = 9.0
var health: float = 100.0
var armor: float = 100.0
var stamina: float = 100.0
var last_hostile: float = -10.0
var dead: bool = false
var car: Car = null
var enabled: bool = false
var _fall_v: float = 0.0
var _muzzle_t: float = 0.0
var _bloom: float = 0.0        # dispersion extra por disparar seguido
var _recoil_acc: float = 0.0   # retroceso de camara pendiente de recuperar

## Ayuda de punteria: si hay un enemigo cerca de la mira, el disparo se curva suavemente hacia su pecho.
func _assist_dir(fwd: Vector3, dist: float) -> Vector3:
	var cone: float = deg_to_rad(7.0 if aiming else 4.0) * (1.7 if TouchState.active else 1.0)
	var best: Mob = null
	var best_a: float = cone
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m == null or not is_instance_valid(m) or m._dead:
			continue
		var to: Vector3 = (m.global_position + Vector3(0, 1.2, 0)) - cam.global_position
		var d: float = to.length()
		if d < 2.0 or d > minf(dist, 60.0):
			continue
		var a: float = fwd.angle_to(to)
		if a < best_a:
			best_a = a
			best = m
	if best == null:
		return fwd
	var tgt: Vector3 = ((best.global_position + Vector3(0, 1.2, 0)) - cam.global_position).normalized()
	return fwd.slerp(tgt, 0.75 if aiming else 0.45).normalized()
var _turn_rate: float = 0.0
var human: Humanoid = null

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8 | 16
	floor_snap_length = 0.55
	floor_max_angle = deg_to_rad(52)
	add_to_group("player")
	add_to_group("creature")

	if world != null and world.get("assets") != null:
		assets = world.assets
	if assets != null:
		var avail: Array = assets.port_data.get("availablePeds", [])
		for s in avail:
			skins.append(str(s))
	if skins.is_empty():
		for s in DEFAULT_SKINS:
			skins.append(s)

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.80
	cs.shape = cap
	cs.position.y = 0.90
	add_child(cs)

	body_root = Node3D.new()
	body_root.rotation.y = yaw + PI
	add_child(body_root)
	ped_holder = Node3D.new()
	ped_holder.rotation.y = PI   # GTA skinned peds face -Z; rotate PI so local +Z is face
	body_root.add_child(ped_holder)
	_elytra_mesh = _create_elytra_mesh()
	body_root.add_child(_elytra_mesh)

	if assets != null:
		body_root.add_child(assets.create_contact_shadow(0.46, 0.46, 0.52))

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.78, 0.35)
	muzzle_light.light_energy = 4.2
	muzzle_light.omni_range = 8.0
	muzzle_light.shadow_enabled = false
	muzzle_light.visible = false
	body_root.add_child(muzzle_light)

	_voxel_skin = VoxelProfile.current_skin()
	_choose_block(VoxelProfile.block_index(), false)
	_apply_skin(0)
	if VoxelProfile.avatar_enabled() or OS.get_cmdline_user_args().has("--voxel-avatar"):
		set_voxel_avatar(true, false)

	_boom_shape.radius = 0.22
	cam = Camera3D.new()
	cam.top_level = true
	cam.far = 750.0
	cam.fov = 70.0
	add_child(cam)
	cam.make_current()

	outline = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 1.02
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.2, 0.95, 1.0, 0.24)
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = om
	outline.mesh = bm
	outline.top_level = true
	add_child(outline)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _create_elytra_mesh() -> MeshInstance3D:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(side * 0.17, 1.43, -0.19)
		var outer := Vector3(side * 1.15, 1.31, -0.43)
		var tip := Vector3(side * 1.51, 1.13, -0.84)
		var tail := Vector3(side * 0.32, 1.13, -0.83)
		for point in [hinge, outer, tip, hinge, tip, tail]:
			geometry.add_vertex(point)
	geometry.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#55564f")
	mat.roughness = 0.84
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vis := MeshInstance3D.new()
	vis.mesh = geometry.commit()
	vis.material_override = mat
	vis.visible = false
	return vis

func is_voxel_avatar() -> bool:
	return _voxel_mode

func set_voxel_avatar(active: bool, persist: bool = true) -> void:
	if body_root == null or (active and (car != null or dead or not enabled and cam != null)):
		return
	_voxel_mode = active
	if active:
		_voxel_skin = VoxelProfile.current_skin()
		if _voxel_actor == null:
			_voxel_actor = VoxelAvatar.new()
			body_root.add_child(_voxel_actor)
		_voxel_actor.setup(_voxel_skin, VoxelSkinAtlas.read_skin() if _voxel_skin == 0 else null)
	if is_instance_valid(_voxel_actor):
		_voxel_actor.visible = active
	ped_holder.visible = not active
	if is_instance_valid(human):
		human.visible = not active
	if active:
		first_person = false
		if cam_mode == 2:
			cam_mode = 0
	if persist:
		VoxelProfile.set_avatar(active)

func sync_voxel_skin_from_profile() -> void:
	if not _voxel_mode or not is_instance_valid(_voxel_actor):
		return
	var index := VoxelProfile.current_skin()
	if _voxel_skin != index:
		_voxel_skin = index
		_voxel_actor.setup(index, VoxelSkinAtlas.read_skin() if index == 0 else null)

func _voxel_launch() -> bool:
	if not _voxel_mode or not is_on_floor() or elytra.active:
		return false
	elytra.land()
	if not elytra.toggle(false, 0.0) or not elytra.request_boost():
		return false
	# A short in-game jump feeds the same bounded glider as an airborne start.
	velocity.y = 7.5
	aiming = false
	crouching = false
	first_person = false
	if cam_mode == 2: cam_mode = 0
	_set_elytra_visual()
	return true

func _set_elytra_visual() -> void:
	if is_instance_valid(_elytra_mesh):
		_elytra_mesh.visible = elytra.active and car == null and not dead
	floor_snap_length = 0.0 if elytra.active else 0.55

func _toggle_elytra() -> void:
	if not enabled or dead or car != null or fly:
		return
	if _voxel_launch():
		if game != null:
			game.toast("Despegue voxel · Mayús+Espacio: cohete (%d)" % elytra.rockets)
		return
	if elytra.toggle(is_on_floor(), velocity.y):
		if elytra.active:
			aiming = false
			crouching = false
		_set_elytra_visual()
		if game != null:
			game.toast("Élitros abiertos · Mayús+Espacio: cohete (%d)" % elytra.rockets if elytra.active else "Élitros cerrados")
	elif game != null:
		game.toast("Salta desde altura y pulsa N al bajar")

func _boost_elytra() -> void:
	if elytra.request_boost() and game != null:
		game.toast("Impulso · %d cohetes" % elytra.rockets)
		if game.has_method("play_sfx"):
			game.play_sfx("wind", -10.0, 1.15)
	elif elytra.rockets <= 0 and game != null:
		game.toast("Sin cohetes: aterriza para recargar")

func current_skin_name() -> String:
	if _voxel_mode:
		return _voxel_actor.skin_name() if is_instance_valid(_voxel_actor) else "Avatar voxel"
	if skins.is_empty():
		return "FAM1"
	return skins[skin_idx % skins.size()].to_upper()

var _block_catalog: BlockCatalogUI
var _block_palette: PackedInt32Array = Blocks.build_palette()
var _block_selection := 4
var _block_weapon: Dictionary = WEAPON_DEFS[8].duplicate()

func current_weapon() -> Dictionary:
	if slot == 8:
		return _block_weapon
	return WEAPON_DEFS[clampi(slot, 0, WEAPON_DEFS.size() - 1)]

func _choose_block(index: int, announce: bool = true) -> void:
	_block_selection = posmod(index, _block_palette.size())
	_block_weapon["name"] = Blocks.NAMES[_block_palette[_block_selection]]
	if announce:
		VoxelProfile.set_block_index(_block_selection)
	if announce and game != null:
		game.toast("Bloque: %s | clic derecho coloca" % _block_weapon["name"])

func _show_block_catalog() -> void:
	if not is_instance_valid(_block_catalog):
		_block_catalog = preload("res://scripts/block_catalog_ui.gd").new()
		add_child(_block_catalog)
		_block_catalog.picked.connect(_choose_block)
	_block_catalog.toggle(_block_selection)

func _apply_skin(idx: int) -> void:
	skin_idx = posmod(idx, maxi(1, skins.size()))
	for c in ped_holder.get_children():
		ped_holder.remove_child(c)
		c.queue_free()
	if is_instance_valid(human):
		human.visible = false
		human.queue_free()
	human = null
	animator = null
	weapon_attach = null
	weapon_mesh_node = null

	# Ped real con esqueleto (modelo + textura de gamedata/sa); si no hay datos, Humanoid procedural
	var built: Dictionary = {}
	if assets != null and not skins.is_empty():
		built = assets.create_skinned_ped(skins[skin_idx])
	if not built.is_empty() and built.get("skeleton", null) != null:
		ped_holder.add_child(built["root"] as Node3D)
		var skel: Skeleton3D = built["skeleton"]
		animator = PedAnimatorScript.new(skel, float(built.get("side_sign", 1.0)), float(built.get("base_pelvis_y", 0.93)))
		weapon_attach = BoneAttachment3D.new()
		weapon_attach.bone_name = "b_6"   # mano derecha
		skel.add_child(weapon_attach)
		weapon_mesh_node = MeshInstance3D.new()
		weapon_mesh_node.scale = Vector3(0.68, 0.68, 0.68)
		weapon_mesh_node.rotation = Vector3(0.0, PI * 0.5, 0.0)
		weapon_mesh_node.position = Vector3(0.02, -0.22, -0.06)
		weapon_attach.add_child(weapon_mesh_node)
	else:
		human = Humanoid.new()
		body_root.add_child(human)
		human.build_from(Humanoid.player_look())
	if _voxel_mode:
		ped_holder.hide()
		if is_instance_valid(human):
			human.hide()
	_refresh_weapon_mesh()

func _refresh_weapon_mesh() -> void:
	if weapon_mesh_node == null or assets == null:
		return
	var w: Dictionary = current_weapon()
	var mname: String = str(w.get("model", ""))
	if mname == "":
		weapon_mesh_node.visible = false
		return
	var wm := assets.get_weapon_mesh(mname)
	if wm != null:
		weapon_mesh_node.mesh = wm
		weapon_mesh_node.visible = true
	else:
		weapon_mesh_node.visible = false

func _unhandled_input(ev: InputEvent) -> void:
	if game != null and game.has_method("handle_menu_input") and game.handle_menu_input(ev):
		return
	if is_instance_valid(_block_catalog) and _block_catalog.visible:
		if ev is InputEventKey and ev.pressed and ev.physical_keycode in [KEY_TAB, KEY_ESCAPE]:
			_block_catalog.close()
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = 0.0018 if aiming else 0.0024
		yaw -= ev.relative.x * sens
		look_idle = 0.0
		pitch = clampf(pitch - ev.relative.y * sens, -1.35, 1.15)
	elif ev is InputEventMouseButton and ev.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif ev.button_index == MOUSE_BUTTON_RIGHT and car == null and slot == 8:
			_pending_voxel_place = true
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			slot = posmod(slot - 1, WEAPON_DEFS.size())
			_refresh_weapon_mesh()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			slot = posmod(slot + 1, WEAPON_DEFS.size())
			_refresh_weapon_mesh()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.physical_keycode
		if slot == 8 and _voxel_mode and car == null:
			if k == KEY_I:
				_recipe_until = 0 if _recipe_until > Time.get_ticks_msec() else Time.get_ticks_msec() + 12000
				get_viewport().set_input_as_handled()
				return
			if ev.shift_pressed and k >= KEY_1 and k <= KEY_5:
				var result := SurvivalInventory.craft(k - KEY_1)
				if result != Blocks.AIR:
					_choose_block(_block_palette.find(result), false)
					VoxelProfile.set_block_index(_block_selection)
					game.toast("Fabricaste %s ×%d." % [Blocks.NAMES[result], SurvivalInventory.count(result)])
				else:
					game.toast("Te faltan materiales o espacio. Pulsa I para ver las recetas.")
				get_viewport().set_input_as_handled()
				return
		if k >= KEY_1 and k <= KEY_9:
			slot = k - KEY_1
			_refresh_weapon_mesh()
			if slot == 8:
				_choose_block(VoxelProfile.block_index(), false)
				if game != null:
					game.toast("Bloques: TAB catálogo · clic derecho coloca · I recetas y crafteo" if _voxel_mode else "Bloques: TAB catálogo · clic derecho coloca")
		if slot == 8 and car == null:
			if k == KEY_TAB:
				_show_block_catalog()
				get_viewport().set_input_as_handled()
				return
			if k in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_PAGEUP, KEY_PAGEDOWN]:
				var direction := -1 if k in [KEY_BRACKETLEFT, KEY_PAGEUP] else 1
				_choose_block(_block_selection + direction * (10 if ev.shift_pressed else 1))
				get_viewport().set_input_as_handled()
				return
		match k:
			KEY_N:
				_toggle_elytra()
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				if ev.shift_pressed and elytra.active:
					_boost_elytra()
					get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E, KEY_F:
				if k == KEY_E and game != null and game.city_yard != null and game.city_yard.try_portal(game):
					get_viewport().set_input_as_handled()
					return
				toggle_car()
			KEY_V:
				cam_mode = (cam_mode + 1) % 3
				first_person = (cam_mode == 2)
				var labels := ["GTA 6 DINAMICA", "HOMBRO CERCANO", "PRIMERA PERSONA"]
				if game != null:
					game.toast("Camara: " + labels[cam_mode])
			KEY_C:
				if car == null:
					crouching = not crouching
			KEY_ALT:
				if car == null and is_on_floor() and animator != null:
					animator.trigger_roll()
			KEY_K:
				if ev.ctrl_pressed:
					set_voxel_avatar(not _voxel_mode)
					if _voxel_mode:
						slot = 8
						_choose_block(VoxelProfile.block_index(), false)
					_refresh_weapon_mesh()
					if game != null:
						game.toast("Busca el Patio de Materiales · Clic izq.: minar · I: recetas" if _voxel_mode else "Avatar de San Andreas")
				elif _voxel_mode and is_instance_valid(_voxel_actor):
					_voxel_skin = posmod(_voxel_skin + 1, VoxelProfile.SKINS)
					VoxelProfile.set_skin(_voxel_skin)
					_voxel_actor.setup(_voxel_skin, VoxelSkinAtlas.read_skin() if _voxel_skin == 0 else null)
					if game != null:
						game.toast(current_skin_name())
				else:
					_apply_skin(skin_idx + 1)
					if game != null:
						game.toast("Skin: " + current_skin_name())
			KEY_G:
				if car != null:
					if game != null and game.has_method("play_sfx"):
						game.play_sfx("horn", -8.0, 1.0)
				else:
					_social_interact(true)
			KEY_H:
				if car != null:
					car.trigger_hydraulics()
				else:
					_social_interact(false)
			KEY_Y:
				_recruit_grove()
			KEY_X:
				_tip_npc()
			KEY_F4:
				if ev.ctrl_pressed:
					fly = not fly
					elytra.cancel()
					_set_elytra_visual()
					get_viewport().set_input_as_handled()
					if game != null:
						game.toast("Modo Vuelo: " + ("ON" if fly else "OFF"))
			KEY_T:
				if car != null:
					car.global_transform = Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 1.5, 0))
					car.linear_velocity = Vector3.ZERO
					car.angular_velocity = Vector3.ZERO
				elif game != null and game.has_method("advance_time"):
					game.advance_time()

func _social_interact(friendly: bool) -> void:
	var th := _aim(14.0, 16 | 1)
	if th.is_empty() or not (th["collider"] is Mob):
		if game != null:
			game.toast("Apunta a un NPC cercano y pulsa [G] Saludar o [H] Provocar")
		return
	var m := th["collider"] as Mob
	if m.dead_flag() or m.mind == null:
		return
	if friendly:
		m.mind.on_player_greet()
		if game != null:
			game.toast("Saludaste a %s (%s)" % [m.mind.npc_name, m.mind.opinion_text()])
	else:
		m.mind.on_player_taunt()
		if m.brain != null:
			if m.kind in [Mob.Kind.COP, Mob.Kind.BALLAS, Mob.Kind.VAGOS, Mob.Kind.AZTECAS, Mob.Kind.TRIADS, Mob.Kind.GANG_A, Mob.Kind.GANG_B] or float(m.mind.traits.get("courage", 0.4)) > 0.65:
				m.brain.target = self
				m.brain.state = MobBrain.S.FIGHT if m.has_gun else MobBrain.S.CHASE
				m.brain.t = 12.0
			else:
				m.brain.look_pos = global_position
				m.brain.state = MobBrain.S.FLEE
				m.brain.t = 7.0
		if game != null:
			game.toast("Provocaste a %s!" % m.mind.npc_name)

func _tip_npc() -> void:
	if car != null or game == null:
		return
	var th := _aim(12.0, 16 | 1)
	if th.is_empty() or not (th["collider"] is Mob):
		game.toast("Apunta a un NPC cercano y pulsa [X] para darle $50 de propina")
		return
	var m := th["collider"] as Mob
	if m.dead_flag() or m.mind == null:
		return
	if int(game.get("cash")) < 50:
		game.toast("No tienes suficiente dinero ($50)")
		return
	game.cash -= 50
	m.mind.on_player_tip()
	if game.has_method("play_sfx"):
		game.play_sfx("cash", -7.0, 1.1)
	game.toast("Le diste $50 a %s! Ahora te aprecia." % m.mind.npc_name)

func _recruit_grove() -> void:
	var count: int = 0
	for n in get_tree().get_nodes_in_group("mob"):
		var m := n as Mob
		if m != null and not m.dead_flag() and m.kind == Mob.Kind.GROVE:
			if m.global_position.distance_to(global_position) < 22.0 and m.brain != null:
				m.brain.recruit_follow(self)
				count += 1
				if count >= 3:
					break
	if game != null:
		if count > 0:
			game.toast("Reclutados %d homies de Grove Street!" % count)
		else:
			game.toast("Acerca a miembros de Grove Street (verde) para reclutar con [Y]")

func toggle_car() -> void:
	if car != null:
		force_exit_car(false)
		return
	var best: Car = null
	var bd: float = 5.2
	for c in get_tree().get_nodes_in_group("car"):
		var cv := c as Car
		if cv == null or cv.wrecked:
			continue
		var d: float = cv.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = cv
	if best == null:
		return
	if best.driver == Car.Driver.AI or best.driver == Car.Driver.COP:
		game.on_carjack(best)
	elytra.cancel()
	_set_elytra_visual()
	car = best
	car.driver = Car.Driver.PLAYER
	body_root.visible = false
	(get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	game.toast("%s  |  W/S Acelerar  Shift Nitro  Espacio Drift  H Hidraulica  E Salir" % str(car.spec.get("name", "Auto")))

func force_exit_car(_wreck: bool = false) -> void:
	if car == null:
		return
	var c := car
	car = null
	if is_instance_valid(c):
		if c.driver == Car.Driver.PLAYER:
			c.driver = Car.Driver.NONE
		global_position = c.global_position + c.global_transform.basis.x * 2.4 + Vector3(0, 0.9, 0)
	velocity = Vector3.ZERO
	body_root.visible = true
	(get_child(0) as CollisionShape3D).disabled = false

## Camara por arrastre tactil: se aplica a frecuencia de render (no de fisica) para que responda al instante.
const TOUCH_RAD_PER_PX := 0.0046

func _process(_delta: float) -> void:
	if TouchState.active:
		var tl: Vector2 = TouchState.take_look()
		if tl != Vector2.ZERO and not dead:
			var k: float = TOUCH_RAD_PER_PX * (0.62 if aiming else 1.0)
			yaw -= tl.x * k
			pitch = clampf(pitch - tl.y * k, -1.35, 1.15)
			look_idle = 0.0

func _physics_process(delta: float) -> void:
	_bloom = maxf(0.0, _bloom - delta * 0.05)
	if _recoil_acc > 0.0:
		var rec: float = minf(_recoil_acc, delta * 0.22)
		pitch -= rec
		_recoil_acc -= rec
	if _muzzle_t > 0.0:
		_muzzle_t -= delta
		if _muzzle_t <= 0.0:
			muzzle_light.visible = false

	if not enabled or dead:
		if elytra.active:
			elytra.cancel()
			_set_elytra_visual()
		if dead and animator != null:
			animator.update(delta, {"dead": true})
		_update_camera(delta)
		return

	if car != null:
		aiming = false
		if not is_instance_valid(car):
			car = null
			body_root.visible = true
			(get_child(0) as CollisionShape3D).disabled = false
		else:
			global_position = car.global_position
			if car.linear_velocity.length() > 3.2:
				yaw = lerp_angle(yaw, car.rotation.y + PI, minf(1.0, delta * 2.0))
	else:
		var w: Dictionary = current_weapon()
		var can_aim: bool = (not bool(w.get("melee", false))) and (not bool(w.get("block", false)))
		aiming = not elytra.active and can_aim and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		_walk(delta)
		if _pending_voxel_place:
			_pending_voxel_place = false
			_place()
		cd -= delta
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or slot != 8:
			_reset_mining()
		if not elytra.active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and cd <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_use()
	_update_camera(delta)
	_update_outline()

func _walk(delta: float) -> void:
	var bas := Basis(Vector3.UP, yaw)
	var dir := Vector3.ZERO
	var analog: float = 1.0   # intensidad del joystick (0..1): empujar poco = caminar despacio
	if Input.is_physical_key_pressed(KEY_W): dir -= bas.z
	if Input.is_physical_key_pressed(KEY_S): dir += bas.z
	if Input.is_physical_key_pressed(KEY_A): dir -= bas.x
	if Input.is_physical_key_pressed(KEY_D): dir += bas.x
	if TouchState.active and TouchState.move.length_squared() > 0.0004:
		dir = (-bas.z) * TouchState.move.y + bas.x * TouchState.move.x
		analog = clampf(TouchState.move.length(), 0.0, 1.0)
	dir = dir.normalized()

	var want_sprint: bool = not elytra.active and Input.is_physical_key_pressed(KEY_SHIFT) and dir.length() > 0.1 and not aiming and not crouching and stamina > 4.0
	if want_sprint:
		stamina = maxf(0.0, stamina - 18.0 * delta)
	else:
		stamina = minf(100.0, stamina + 24.0 * delta)

	var spd: float = 9.8 if want_sprint else (3.0 if (crouching or aiming) else 5.2)
	if analog < 0.999 and not want_sprint:
		spd *= lerpf(0.3, 1.0, analog)
	var prev_yaw: float = body_root.rotation.y
	if elytra.active:
		var face := -bas.z
		body_root.rotation.y = lerp_angle(prev_yaw, atan2(face.x, face.z), minf(1.0, delta * 6.0))
	elif aiming:
		var cam_fwd := -bas.z
		body_root.rotation.y = lerp_angle(prev_yaw, atan2(cam_fwd.x, cam_fwd.z), minf(1.0, delta * 15.0))
	elif dir.length() > 0.1:
		body_root.rotation.y = lerp_angle(prev_yaw, atan2(dir.x, dir.z), minf(1.0, delta * 11.0))
	_turn_rate = wrapf(body_root.rotation.y - prev_yaw, -PI, PI) / maxf(0.001, delta)

	var gliding := elytra.active
	if gliding:
		var view_dir := -(bas * Basis(Vector3.RIGHT, pitch)).z
		velocity = elytra.step(velocity, view_dir, delta)
		_fall_v = minf(0.0, velocity.y)
	elif fly:
		var up: float = 0.0
		if Input.is_physical_key_pressed(KEY_SPACE): up += 1.0
		if Input.is_physical_key_pressed(KEY_CTRL): up -= 1.0
		velocity = dir * spd * 3.0 + Vector3(0, up * 16.0, 0)
	else:
		var planar := Vector2(velocity.x, velocity.z)
		var wanted := Vector2(dir.x, dir.z) * spd
		var accel: float = (27.0 if is_on_floor() else 10.0) if dir.length_squared() > 0.01 else 34.0
		planar = planar.move_toward(wanted, accel * delta)
		velocity.x = planar.x
		velocity.z = planar.y
		if is_on_floor():
			if _fall_v < -16.0:
				damage((-_fall_v - 16.0) * 6.0, Vector3.ZERO)
			_fall_v = 0.0
			velocity.y = 7.4 if Input.is_physical_key_pressed(KEY_SPACE) else -0.5
		else:
			velocity.y = maxf(velocity.y - 20.5 * delta, -22.0)
			_fall_v = velocity.y
	move_and_slide()
	if is_on_floor() and not fly and (gliding or elytra.rockets < ElytraFlight.MAX_ROCKETS):
		var impact := _fall_v
		elytra.land()
		_set_elytra_visual()
		if gliding:
			_fall_v = 0.0
			if impact < -14.0:
				damage((-impact - 14.0) * 4.0, Vector3.ZERO)
	var real := get_real_velocity()
	var flat := Vector3(real.x, 0.0, real.z)
	var hspd := flat.length()
	var travel := flat.normalized()
	var forward: float = travel.dot(body_root.global_basis.z)
	var side: float = travel.dot(body_root.global_basis.x)

	if _voxel_mode and is_instance_valid(_voxel_actor):
		_voxel_actor.animate(delta, hspd, elytra.active, is_on_floor(), crouching)
	elif animator != null:
		var w: Dictionary = current_weapon()
		var holding_gun: bool = (not bool(w.get("melee", false))) and (not bool(w.get("block", false))) and (not bool(w.get("grenade", false)))
		var is_2h: bool = str(w.get("model", "")) in ["ak47", "chromegun", "rocketla", "katana"]
		animator.update(delta, {
			"speed": hspd,
			"sprint": want_sprint,
			"grounded": is_on_floor(),
			"vertical_speed": velocity.y,
			"travel_forward": forward,
			"travel_side": side,
			"head_pitch": -pitch * (0.30 if aiming else 0.16),
			"aiming": aiming,
			"holding_gun": holding_gun,
			"two_handed": is_2h,
			"crouching": crouching,
			"turn_rate": _turn_rate,
			"mode": "aim" if aiming else ("run" if want_sprint else ("walk" if hspd > 0.35 else "idle"))
		})
	elif human != null:
		var amode: String = "aim" if aiming else ("run" if want_sprint else ("walk" if hspd > 0.35 else "idle"))
		if crouching: amode = "crouch"
		human.animate(delta, hspd, amode, {"air": not is_on_floor() and not fly, "vertical_speed": velocity.y, "travel_forward": forward, "travel_side": side, "pitch": pitch, "turn": _turn_rate})

func _update_camera(delta: float) -> void:
	var target_fov: float = 52.0 if aiming else (76.0 if (car != null and car.speed_kmh() > 60.0) else 70.0)
	if not aiming and not first_person and game != null and game.get("physics_mod") != null:
		target_fov += game.physics_mod.camera_lens_pulse()
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-delta * 9.0))
	look_idle += delta
	if car != null and look_idle > 1.4 and not dead:
		var f: Vector3 = car.global_transform.basis.z
		if car.linear_velocity.length() > 2.5 and car.forward_speed() < -2.0:
			f = -f
		var want_yaw: float = atan2(-f.x, -f.z)
		var k: float = clampf(0.9 + car.linear_velocity.length() * 0.08, 0.9, 4.0)
		yaw = lerp_angle(yaw, want_yaw, minf(1.0, delta * k))
		pitch = lerpf(pitch, -0.20, minf(1.0, delta * 1.5))
	var eye_y: float = 1.25 if crouching else 1.62
	var cb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var shoulder_x: float = 0.58 if (aiming or cam_mode == 1) else (0.28 if car == null else 0.0)
	var target := global_position + Vector3(0, eye_y, 0) + cb.x * shoulder_x
	if first_person and car == null:
		_boom_length = -1.0
		cam.global_transform = Transform3D(cb, global_position + Vector3(0, eye_y, 0))
		body_root.visible = false
		return
	if car == null and not dead:
		body_root.visible = true
	var base_d: float = 5.2 if (_voxel_mode and elytra.active) else (2.4 if aiming else (3.2 if cam_mode == 1 else cam_dist))
	var dist: float = base_d * (1.65 if car != null else 1.0)
	var anchor := global_position + Vector3(0, eye_y, 0)
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [get_rid()]
	if car != null:
		excluded.append(car.get_rid())
	# Sweep the shoulder separately so the boom never starts across a wall.
	if shoulder_x > 0.0:
		target = anchor + cb.x * _camera_clearance(space, anchor, cb.x * shoulder_x, excluded)
	var free := _camera_clearance(space, target, cb.z * dist, excluded)
	# Contract right away at a wall; extend smoothly only after space opens.
	if _boom_length < 0.0 or free < _boom_length:
		_boom_length = free
	else:
		_boom_length = lerpf(_boom_length, free, 1.0 - exp(-delta * 8.0))
	cam.global_transform = Transform3D(cb, target + cb.z * _boom_length)

func _camera_clearance(space: PhysicsDirectSpaceState3D, origin: Vector3, motion: Vector3, excluded: Array[RID]) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _boom_shape
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.motion = motion
	query.collision_mask = 1
	query.exclude = excluded
	var limits := space.cast_motion(query)
	var distance := motion.length()
	var safe := distance * limits[0] if limits.size() == 2 else distance
	# A ray with hit_from_inside covers sweeps already overlapping a surface.
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + motion, 1, excluded)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		safe = minf(safe, maxf(0.0, origin.distance_to(hit["position"]) - _boom_shape.radius))
	return safe

func _aim(dist: float, mask: int = 1 | 2 | 8 | 16, areas: bool = false) -> Dictionary:
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * dist
	var ex: Array[RID] = [get_rid()]
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, ex)
	q.collide_with_areas = areas
	return get_world_3d().direct_space_state.intersect_ray(q)

func _target_block(place: bool) -> Variant:
	var hit := _aim(9.0 + cam_dist, 1 | Blocks.PICK_LAYER, true)
	if hit.is_empty():
		return null
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if p.distance_to(global_position) > 9.0:
		return null
	var collider: Object = hit["collider"]
	if collider.has_meta("block_pos"):
		var cell: Vector3i = collider.get_meta("block_pos")
		if not place:
			return cell
		var a := n.abs()
		if a.x >= a.y and a.x >= a.z:
			return cell + Vector3i(1 if n.x >= 0 else -1, 0, 0)
		if a.y >= a.z:
			return cell + Vector3i(0, 1 if n.y >= 0 else -1, 0)
		return cell + Vector3i(0, 0, 1 if n.z >= 0 else -1)
	var q := p + n * (0.05 if place else -0.05)
	return Vector3i(floori(q.x), roundi(p.y) if place and n.y > 0.7 else floori(q.y), floori(q.z))

func _update_outline() -> void:
	var b = _target_block(false) if car == null and slot == 8 else null
	outline.visible = b != null and (world.get_block(b) != Blocks.AIR or (_voxel_mode and game != null and game.city_yard != null and game.city_yard.id_at(b) != Blocks.AIR))
	if outline.visible:
		outline.global_position = Vector3(b) + Vector3(0.5, 0.5, 0.5)

func _reset_mining() -> void:
	_mine_at = null
	_mine_blows = 0
	_mining_status = ""

func _mine_city_yard(cell: Vector3i) -> bool:
	if not _voxel_mode or game == null or game.city_yard == null:
		return false
	var id: int = game.city_yard.id_at(cell)
	if id == Blocks.AIR:
		_reset_mining()
		return false
	if _mine_at != cell:
		_mine_blows = 0
		_mine_at = cell
	_mine_blows += 1
	var need: int = game.city_yard.blows_at(cell)
	if _mine_blows < need:
		_mining_status = "%s · picando %d/%d" % [Blocks.NAMES[id], _mine_blows, need]
		return true
	_reset_mining()
	if game.city_yard.harvest(cell) != Blocks.AIR:
		game.toast("Recogiste %s ×%d." % [Blocks.NAMES[id], SurvivalInventory.count(id)])
	else:
		game.toast("No pude guardar ese material o no queda espacio.")
	return true

func _use() -> void:
	var fwd := -cam.global_transform.basis.z
	var w: Dictionary = current_weapon()
	cd = float(w.get("rate", 0.22))
	var sfx: String = str(w.get("sfx", "pistol"))
	if game != null and game.has_method("play_sfx"):
		game.play_sfx(sfx, -7.5, randf_range(0.93, 1.08))

	if bool(w.get("grenade", false)):
		_throw(false, fwd)
		return
	if bool(w.get("rocket", false)):
		if animator != null:
			animator.trigger_recoil()
		_throw(true, fwd)
		return
	if bool(w.get("block", false)):
		# Use the same reach and pick rules as the construction outline.
		var cell = _target_block(false)
		if cell == null:
			_reset_mining()
		elif not _mine_city_yard(cell):
			var old: int = world.get_block(cell)
			if Blocks.breakable(old) and (not _voxel_mode or SurvivalInventory.add(old)):
				if world.break_block(cell, fwd * 3.0) != Blocks.AIR:
					if animator != null and not _voxel_mode:
						animator.trigger_punch()
					if game != null:
						game.on_block_broken(Vector3(cell) + Vector3.ONE * .5)
						if _voxel_mode:
							game.toast("Recogiste %s ×%d." % [Blocks.NAMES[old], SurvivalInventory.count(old)])
		return
	if bool(w.get("melee", false)):
		if animator != null:
			animator.trigger_punch()
		var hit := _aim(float(w.get("range", 3.5)) + cam_dist, 16)
		if not hit.is_empty() and hit["collider"] is Mob:
			last_hostile = Time.get_ticks_msec() / 1000.0
			(hit["collider"] as Mob).damage(float(w.get("dmg", 35.0)), fwd * 5.0 + Vector3(0, 2, 0), self)
			return
		var oh := _aim(4.8 + cam_dist, 1)
		if not oh.is_empty() and world.hit_object(oh["collider"], fwd):
			game.on_block_broken(oh["position"])
		return

	# Firearms
	if animator != null:
		animator.trigger_recoil()
	muzzle_light.position = Vector3(0.25, 1.38, 0.72)
	muzzle_light.visible = true
	_muzzle_t = 0.05
	var pellets: int = int(w.get("pellets", 1))
	fwd = _assist_dir(fwd, float(w.get("range", 120.0)))
	var dmg: float = float(w.get("dmg", 30.0))
	var rng_dist: float = float(w.get("range", 120.0))
	for i in pellets:
		var spread: float = (0.055 if pellets > 1 else (0.006 if aiming else 0.018)) + _bloom
		var dir := (fwd + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		_shoot_ray(dir, rng_dist, dmg)
	game.on_gunshot(global_position)
	if human != null:
		human.recoil()
	# retroceso: la camara sube un poco y se recupera sola; la dispersion crece si disparas en rafaga
	var kick: float = 0.030 if pellets > 1 else (0.007 if float(w.get("rate", 0.22)) < 0.15 else 0.014)
	if aiming:
		kick *= 0.6
	pitch = clampf(pitch + kick, -1.35, 1.15)
	yaw += randf_range(-kick, kick) * 0.35
	_recoil_acc += kick
	_bloom = minf(0.045, _bloom + (0.004 if aiming else 0.008))

func _place() -> void:
	if slot != 8:
		return
	var b = _target_block(true)
	if b == null:
		return
	var bp: Vector3i = b
	var me := Vector3i(floori(global_position.x), floori(global_position.y), floori(global_position.z))
	if bp == me or bp == me + Vector3i(0, 1, 0):
		return
	var id: int = _block_palette[_block_selection]
	if world.get_block(bp) != Blocks.AIR or (game != null and game.city_yard != null and game.city_yard.id_at(bp) != Blocks.AIR):
		return
	if _voxel_mode and not _clear_build_space(bp):
		return
	if _voxel_mode and not SurvivalInventory.spend(id):
		game.toast("No te queda %s. Pulsa I para ver las recetas." % Blocks.NAMES[id])
		return
	world.set_block(bp, id)
	if _voxel_mode:
		if world.get_block(bp) != id:
			SurvivalInventory.add(id)
		else:
			game.toast("%s ×%d" % [Blocks.NAMES[id], SurvivalInventory.count(id)])

func _clear_build_space(at: Vector3i) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.88
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = box
	params.transform.origin = Vector3(at) + Vector3.ONE * 0.5
	params.collision_mask = 1 | 2 | 4 | 8 | 16
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

func _shoot_ray(dir: Vector3, dist: float, dmg: float) -> void:
	var from := global_position + Vector3(0, 1.38, 0)
	var ray_from := cam.global_position
	var ray_to := ray_from + dir * dist
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1 | 2 | 8 | 16, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := ray_to
	if not hit.is_empty():
		end = hit["position"]
		var c = hit["collider"]
		if c is Mob:
			(c as Mob).damage(dmg, dir * 5.5, self)
		elif c is Car:
			(c as Car).damage(dmg * 0.28)
		elif c is RigidBody3D:
			(c as RigidBody3D).apply_impulse(dir * 38.0, (end - (c as RigidBody3D).global_position))
			if bool((c as Node).get_meta("explosive_barrel", false)) and game != null and game.get("physics_mod") != null:
				game.physics_mod.damage_barrel(c as RigidBody3D, dmg)
			elif c.has_method("damage"):
				c.damage(dmg * 0.35)
		elif c is AnimatableBody3D and c.is_in_group("voxel_boss") and c.has_method("damage"):
			c.damage(dmg, dir)
		elif c is StaticBody3D:
			if game != null and game.get("physics_mod") != null:
				game.physics_mod.spawn_impact_sparks(end, Color(1.0, 0.85, 0.45))
			var p: Vector3 = end - (hit["normal"] as Vector3) * 0.5
			var bp := Vector3i(floori(p.x), floori(p.y), floori(p.z))
			if Blocks.fragile(world.get_block(bp)):
				world.break_block(bp, dir * 4.0)
	game.tracer(from, end, Color(1.0, 0.92, 0.55))

func _throw(rocket: bool, fwd: Vector3) -> void:
	last_hostile = Time.get_ticks_msec() / 1000.0
	var p := Projectile.new()
	p.rocket = rocket
	p.world = world
	p.game = game
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0, 1.55, 0) + fwd * 0.9
	p.launch(fwd)

func damage(amount: float, _dir: Vector3) -> void:
	if dead:
		return
	if animator != null:
		animator.trigger_flinch()
	if armor > 0.0:
		var abs_dmg: float = minf(armor, amount * 0.7)
		armor -= abs_dmg
		amount -= abs_dmg
	health -= amount
	if health <= 0.0:
		health = 0.0
		dead = true
		force_exit_car()
		game.on_player_died()

func on_explosion(center: Vector3, radius: float, power: float) -> void:
	var d: float = global_position.distance_to(center)
	if d < radius:
		damage((1.0 - d / radius) * power * 4.5, (global_position - center).normalized())

func hit_by_vehicle(vel: Vector3, _car: Node) -> void:
	damage(vel.length() * 2.6, vel.normalized())
	velocity = vel * 0.75 + Vector3(0, 4.5, 0)

func respawn(at: Vector3) -> void:
	dead = false
	health = 100.0
	armor = 100.0
	stamina = 100.0
	elytra.land()
	_set_elytra_visual()
	global_position = at
	velocity = Vector3.ZERO
	body_root.visible = true
	(get_child(0) as CollisionShape3D).disabled = false
