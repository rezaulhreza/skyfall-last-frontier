class_name G
## Shared references and tuning for the running match.
static var world: World
static var structures: Structures
static var nav: Nav
static var fx: FX
static var ball: Ballistics
static var battle: Node
static var hud: CanvasLayer
static var player: Fighter
static var fighters: Array[Fighter] = []
static var debug := false
const L_TERRAIN := 1
const L_STRUCT := 2
const L_FIGHTER := 4
const L_PROP := 8
const L_DEBRIS := 16
const L_SOLID := 1 | 2 | 8
const GRADES := ["Salvaged", "Refined", "Advanced", "Prototype", "Singular"]
const GRADE_COL := [Color(0.72, 0.76, 0.80), Color(0.36, 0.86, 0.45), Color(0.30, 0.66, 1.0), Color(0.76, 0.42, 1.0), Color(1.0, 0.70, 0.22)]
const RES := ["alloy", "fibre", "crystal"]
const RES_COL := {alloy = Color(0.74, 0.82, 0.90), fibre = Color(0.58, 0.86, 0.38), crystal = Color(0.62, 0.50, 1.0)}
