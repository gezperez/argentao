extends RefCounted
## One body as a player sees it: the same field names as Entity (so draw
## code reads `e.hp` as before) but plain data. Other players' and
## creatures' bags are never here; `me` carries the private part.

var id := 0
var kind := "npc"
var template := ""
var class_id := ""
var race_id := ""
var display_name := ""
var gender := "male"
var head := 0
var side := ""
var group := -1
var army := ""
var rank := 0
var color := "ffffff"
var tint := ""
var pos := Vector2i.ZERO
var prev_pos := Vector2i.ZERO
var heading := Vector2i(0, 1)
var hp := 1
var max_hp := 1
var level := 1
var alive := true
var ghost := false
var hidden := false
var hostile := false
var sailing := false
var mounted := ""
var meditating := false
var carrying := ""
var activity := ""
var errand := ""
var booked := -1
var moved_tick := -1000
var move_delay := 6
var target_id := -1
var zone := ""
var equipment := {}
## Ticks left (relative to the snapshot's tick): move, attack, cast, item.
var cooldown := {"move": 0, "attack": 0, "cast": 0, "item": 0}
## Effect name -> ticks left.
var effects := {}
## What anyone can see of anyone.
var cast_at := 0
var next_blow := {}
var gate_at := 0
var claimed_by := -1
var rich := false
var reputation := {}
var threat := {}
## Relative to the player of this snapshot (worked out by the link).
var friend := false
var enemy := false
var mate := false
var ghost_friend := false
var ignores_me := false
var townsfolk := false
## Only when the screen asked for the AI debug lines (link.debug).
var debug_line := ""
var debug_team_line := ""

## Private to `me`.
var private := false
var mana := 0
var max_mana := 0
var sta := 0
var max_sta := 0
var xp := 0
var gold := 0
var min_hit := 1
var max_hit := 1
var armor := 0
var hp_gain := 0
var mana_gain := 0
var attrs := {}
var skills := {}
var inventory := {}
var bank := {}
var bank_gold := 0
var hotbar: Array = []
var learned: Array = []
var grandfathered: Array = []
var skill_base := {}
var worn_applied := {}
var bestiary := {}
var army_kills := 0
var ember_kills := 0
var quests := {}
var home_zone := ""
var origin := ""
var pardon_left := -1
var former_side := ""
var safe_mode := true
var newcomer := false
var spell_ready := {}
