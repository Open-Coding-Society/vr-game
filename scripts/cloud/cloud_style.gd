extends RefCounted
## The Cloud world's look in one place: its colors and sizes. They follow
## Aryan's Cloud models (soft white bodies, navy bases, slate trim, a cyan
## accent and amber status lights), so the space, the platform and the
## simple shapes made in code match the models. The menus and the
## instruction panel keep their own look in scripts/ui/menu_theme.gd.

## The sky, from straight up down to the horizon and below.
const SKY_TOP := Color("#0B1630")
const SKY_HORIZON := Color("#1C3358")
const SKY_BOTTOM := Color("#060B18")
const AMBIENT_ENERGY := 0.9
## The one light: soft and cool, from above.
const SUN := Color("#DCE8FF")
const SUN_ENERGY := 0.8

## The floor far below, and its faint grid (meters between lines).
const FLOOR := Color("#08101F")
const GRID_LINE := Color(0.33, 0.83, 0.93, 0.35)
const GRID_CELL := 2.0

## The floating platform and its glowing edge.
const PLATFORM := Color("#16213A")
const EDGE := Color("#55D4EE")
const EDGE_WIDTH := 0.012
const UNDERGLOW := Color(0.33, 0.83, 0.93, 0.25)

## The models' palette, for the pieces made from simple shapes.
const BODY := Color("#E9EEF5")
const NAVY := Color("#1B2A4A")
const SLATE := Color("#4A5A74")
const CYAN := Color("#55D4EE")
const AMBER := Color("#F2B544")
## A link that's broken.
const BROKEN := Color("#E5626A")

## The playable network is Aryan's models at this scale, so it fits on the
## platform within reach (a 1.83 m tower stands 24 cm tall; its link ports,
## 0.9 m up and 0.33 m out, are 12 cm up and 4.3 cm out).
const SCALE := 0.13
## Packets are drawn bigger than the rest, so they're easy to follow.
const PACKET_SCALE := 0.3
## The scenery towers in the distance are full size.
const SCENERY_SCALE := 1.0
## A tower nobody has lit yet: its shape against the sky, no more.
const TOWER_DARK := Color("#2E3C58")
## A lit one's own glow, on top of the light on it.
const TOWER_GLOW := 0.22
