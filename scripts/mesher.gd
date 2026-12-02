class_name Mesher
extends RefCounted
## Greedy voxel mesher: merges coplanar faces of the same block into big quads.
## Produces two surfaces (opaque / glowing) plus triangle soup for collision.

const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const SHADE := [0.84, 0.84, 1.0, 0.58, 0.74, 0.74]
## Per direction: axis along the normal, then the two in-plane axes (u, v).
const AXES := [
	[Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0)],   # +X : u=z, v=y
	[Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0)],   # -X
	[Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],   # +Y : u=x, v=z
	[Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],   # -Y
	[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)],   # +Z : u=x, v=y
	[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)],   # -Z
]

## Immutable clockwise winding. Worker threads can call build() simultaneously.
const CW := [0, 1, 2, 0, 2, 3]
const REVERSED := [0, 3, 2, 0, 2, 1]
const WIND := [CW, REVERSED, CW, REVERSED, REVERSED, CW]

## Emits one quad. `base` is the min corner of the face in block space.
static func _quad(v: PackedVector3Array, nrm: PackedVector3Array, col: PackedColorArray,
		faces: PackedVector3Array, d: int, base: Vector3, du: Vector3, dv: Vector3, c: Color, solid: bool = true) -> void:
	var p := [base, base + du, base + du + dv, base + dv]
	var n := Vector3(DIRS[d])
	for k in WIND[d]:
		var pt: Vector3 = p[k]
		v.append(pt)
		nrm.append(n)
		col.append(c)
		if solid:
			faces.append(pt)

static func build(data: PackedByteArray) -> Dictionary:
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var gv := PackedVector3Array()
	var gn := PackedVector3Array()
	var gc := PackedColorArray()
	var faces := PackedVector3Array()
	var CS := WorldGen.CS
	var H := WorldGen.H
	var P := WorldGen.P
	var PL := WorldGen.PL
	var offs := [1, -1, PL, -PL, P, -P]

	for d in 6:
		var a: Array = AXES[d]
		var an: Vector3i = a[0]
		var au: Vector3i = a[1]
		var av: Vector3i = a[2]
		# extents along each axis (y is special: 1..H-2)
		var n_lo := 1 if an.y == 1 else 0
		var n_hi := H - 1 if an.y == 1 else CS
		var u_hi := H - 1 if au.y == 1 else CS
		var u_lo := 1 if au.y == 1 else 0
		var v_hi := H - 1 if av.y == 1 else CS
		var v_lo := 1 if av.y == 1 else 0
		var uw := u_hi - u_lo
		var vw := v_hi - v_lo
		var mask := PackedByteArray()
		mask.resize(uw * vw)
		for s in range(n_lo, n_hi):
			# build the mask for this slice
			var any := false
			for vi in vw:
				for ui in uw:
					var bp := an * s + au * (u_lo + ui) + av * (v_lo + vi)
					var i := (bp.x + 1) + (bp.z + 1) * P + bp.y * PL
					var b := data[i]
					var m := 0
					var neighbor := data[i + offs[d]]
					var next_to_liquid := neighbor > Blocks.MCPY_OFFSET and neighbor - Blocks.MCPY_OFFSET in [8,9,10,11]
					var liquid := b > Blocks.MCPY_OFFSET and b - Blocks.MCPY_OFFSET in [8,9,10,11]
					if b != 0 and (neighbor == 0 or (next_to_liquid and not liquid)):
						m = b
						any = true
					mask[vi * uw + ui] = m
			if not any:
				continue
			# greedy rectangles over the mask
			for vi in vw:
				var ui := 0
				while ui < uw:
					var b2: int = mask[vi * uw + ui]
					if b2 == 0:
						ui += 1
						continue
					var w := 1
					while ui + w < uw and mask[vi * uw + ui + w] == b2:
						w += 1
					var h := 1
					var grow := true
					while vi + h < vw and grow:
						for k in w:
							if mask[(vi + h) * uw + ui + k] != b2:
								grow = false
								break
						if grow:
							h += 1
					for yy in h:
						for xx in w:
							mask[(vi + yy) * uw + ui + xx] = 0
					var face_s := s + (1 if DIRS[d][_axis_index(an)] > 0 else 0)
					var base := Vector3(an * face_s + au * (u_lo + ui) + av * (v_lo + vi))
					var col: Color = Blocks.COLORS[b2]
					var sh: float = SHADE[d]
					var c := Color(col.r * sh, col.g * sh, col.b * sh, 1.0)
					var solid := b2 <= Blocks.MCPY_OFFSET or b2 - Blocks.MCPY_OFFSET not in [8,9,10,11]
					if Blocks.emissive(b2):
						_quad(gv, gn, gc, faces, d, base, Vector3(au) * w, Vector3(av) * h, c, solid)
					else:
						_quad(ov, on, oc, faces, d, base, Vector3(au) * w, Vector3(av) * h, c, solid)
					ui += w
	return {"ov": ov, "on": on, "oc": oc, "gv": gv, "gn": gn, "gc": gc, "faces": faces}

static func _axis_index(a: Vector3i) -> int:
	return 0 if a.x != 0 else (1 if a.y != 0 else 2)

## Mesh for a free-floating set of blocks (collapsing structures). keys: Vector3i -> block id
static func build_island(blocks: Dictionary, origin: Vector3i) -> Dictionary:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var pts := PackedVector3Array()
	var dummy := PackedVector3Array()
	for key in blocks:
		var bp: Vector3i = key
		var b: int = blocks[key]
		var base_col: Color = Blocks.COLORS[b]
		var p := Vector3(bp - origin)
		var exposed := false
		for d in 6:
			if blocks.has(bp + DIRS[d]):
				continue
			exposed = true
			var a: Array = AXES[d]
			var an: Vector3i = a[0]
			var face := p + Vector3(an) * (1.0 if DIRS[d][_axis_index(an)] > 0 else 0.0)
			var sh: float = SHADE[d]
			_quad(v, nn, cc, dummy, d, face, Vector3(a[1]), Vector3(a[2]),
				Color(base_col.r * sh, base_col.g * sh, base_col.b * sh, 1.0))
		if exposed:
			pts.append(p); pts.append(p + Vector3.ONE)
			pts.append(p + Vector3(1, 0, 0)); pts.append(p + Vector3(0, 1, 1))
	return {"v": v, "n": nn, "c": cc, "pts": pts}
