class_name MetricScale
extends RefCounted
## Reference constants for the project's strict 1:1 real-world metric scale.
##
## Convention: 1 Godot unit = 1.0 metre. Characters have their origin at the
## feet (Y = 0), floors have their walking surface at Y = 0, and every model,
## prop and room dimension is authored in real-world metres. A 1.60 m character
## therefore stands next to a 2.35 m door and under a 3.40 m ceiling exactly as
## a real person would.
##
## These values are documentation / tuning references (scenes keep their baked
## numbers); use them when adding new props so they stay in proportion.

## One Godot unit expressed in metres.
const UNIT_METERS := 1.0

## Character (VRoid AnimeGirl). Native mesh = 1.8145 m, Model scale 0.8818 -> 1.60 m.
const CHARACTER_HEIGHT_M := 1.60
const CHARACTER_RADIUS_M := 0.30
const EYE_HEIGHT_M := 1.48
const CHARACTER_NATIVE_HEIGHT_M := 1.8145
const CHARACTER_MODEL_SCALE := 0.8818

## Bunker architecture (scenes/base_room.tscn).
const CEILING_HEIGHT_M := 3.40       # floor surface (Y = 0) to ceiling underside
const DOOR_HEIGHT_M := 2.35          # heavy bunker blast door leaf
const DOOR_FRAME_HEIGHT_M := 2.80    # jambs + header sign on top of the door
const DOOR_WIDTH_M := 2.32           # door leaf width

## Furniture (actual surface heights used in base_room.tscn).
const WORKBENCH_HEIGHT_M := 0.97     # top surface of the workbench
const STOOL_HEIGHT_M := 0.495        # seat top of the stool

## Camera framing used by player.gd (offset from the player's origin).
const CAMERA_FOCUS_HEIGHT_M := 1.22  # chest / shoulder height
