class_name TipsManager
extends Node
## Contextual controls & gameplay tips system: auto-switching PS/touch hints, first-encounter tip cards,
## 25+ rotating loading screen tips, and the Pause Menu Controls & Survival Guide.

const LOADING_TIPS: Array[String] = [
	"Hold △ (or tap Plate) to insert Armor Plates before pushing into Zone II or Zone III.",
	"Press D-Pad Up to enter Build Mode — funnel zombies through open doorways lined with Floor Spikes and Electric Fields.",
	"Press R3 (Melee) to harvest cars, wooden barricades, crates, and Aether crystals for crafting materials without wasting ammo.",
	"Pack-a-Punch Tier I is in Zone I (5,000 Essence), Tier II is in Zone II (10,000), and Tier III is in Zone III (15,000).",
	"Pack-a-Punch doubles your weapon damage AND expands your magazine and reserve ammo at every tier.",
	"Shatter Blast ammo mod deals 3x damage to Armored Riot zombies and Shield Brutes.",
	"Cryo Freeze slows Sprinters and freezes elites so you can line up easy critical headshots.",
	"Pop Toxic Bloaters near crowds — their death explosion damages surrounding zombies.",
	"Building a sky-base won't stop Acid Spitters, Heavy Manglers, or Aether Disciples — stay mobile and take cover!",
	"Press D-Pad Right to open the Field Crafting Wheel anytime to craft reserve ammo, armor plates, or grenades.",
	"Upgrade fortifications in place from Wood -> Reinforced Stone -> Welded Steel to survive Zone III holdouts.",
	"Outlast Holdout and Safe Crack contracts are much easier when you fortify the choke points before starting.",
	"Your 2 Insured Loadout Slots are always safe even if you die — you can never be soft-locked without a weapon.",
	"Excess Essence at Exfil automatically converts into Rank XP. Spend what you need, extract the rest!",
	"Schematics you extract unlock permanent crafting from your Material Bank — zero real-time wait timers.",
	"Tap ○ while sprinting to perform a tactical slide. With PhD Flopper, sliding triggers an explosive shockwave.",
	"Quick Revive speeds up health regeneration AND grants 1 automatic Solo Self-Revive per run.",
	"Press L1 + R1 when your Field Ability gauge hits 100% to trigger Frenzied Guard, Aether Shroud, Energy Mine, or Healing Aura.",
	"Press D-Pad Down to toggle your tactical weapon flashlight during night cycles or inside dark ruins.",
	"Press Touchpad to open the Tactical Map showing all 3 Threat Zones, Contracts, Pack-a-Punch, and Exfil Beacons.",
	"Endless Free-Roam saves your mega-forts to disk automatically so you can keep building across sessions.",
	"In Extraction Run, you have 45 minutes before the Aether Storm expands from Ground Zero — watch the timer!",
	"Wall Launchers knock zombies backward into Floor Spikes or off elevated platforms for huge crowd control.",
	"Deadshot Daiquiri boosts critical headshot damage by +35% and tightens controller aim assist.",
	"Shoot the glowing plasma arm on Heavy Manglers and the glowing heads on the Zone III Abomination for massive crits.",
	"You can download high-res optional .pck packs in Content Packs & Updates and play 100% offline afterward.",
]

const CONTEXTUAL_TIPS: Dictionary = {
	"first_deploy": {
		"title": "Welcome to Ashfall: Deadzone",
		"body": "Complete green Contracts for Essence, harvest props with {melee}, and press {build_mode} to build traps & walls.",
	},
	"first_harvest": {
		"title": "Harvesting & Materials",
		"body": "Destroyed props drop Timber, Scrap, Masonry, Electronics, and Aether Shards. Open {craft_wheel} to craft gear on the fly.",
	},
	"first_build": {
		"title": "Fortifications & Trap Tunnels",
		"body": "Leave one open path lined with traps — zombies naturally funnel into kill-boxes instead of bashing your walls!",
	},
	"first_zone2": {
		"title": "Entering Zone II: Industrial Core",
		"body": "Enemies are 2.6x tougher here and Acid Spitters & Manglers appear. Upgrade to Pack-a-Punch Tier I or II first.",
	},
	"first_zone3": {
		"title": "WARNING — Zone III: Ground Zero",
		"body": "Maximum threat! Sprinting hordes, Aether Disciples, and The Abomination roam here. Bring PaP II/III and Juggernog.",
	},
	"low_armor": {
		"title": "Armor Broken!",
		"body": "Hold {plate_up} to insert fresh Armor Plates, or craft more plates in the Field Crafting Wheel ({craft_wheel}).",
	},
}

const GUIDE_SECTIONS: Dictionary = {
	"PlayStation Controls": "Move: Left Stick | Sprint: L3 | Look: Right Stick | Aim/Fire: L2/R2\nJump/Mantle: ✕ | Crouch/Slide: ○ | Reload/Interact: □ | Swap/Plate: △ (Hold)\nMelee/Harvest: R3 | Tactical/Lethal: L1/R1 | Field Ability: L1+R1\nBuild Mode: D-Pad Up | Field Craft: D-Pad Right | Flashlight: D-Pad Down | Map: Touchpad | Pause: Options",
	"Threat Zones & Pack-a-Punch": "Zone I (Outskirts): Baseline zombies, PaP I (5,000 Essence).\nZone II (Industrial Core): 2.6x HP, Spitters/Manglers, PaP II (10,000 Essence).\nZone III (Ground Zero): 6x HP, Disciples & Abomination Boss, PaP III (15,000 Essence).",
	"Destruction, Traps & Crafting": "Break cars, crates, barricades, transformers & Aether crystals for 5 material tiers.\nBuild Wood -> Stone -> Steel walls/ramps/floors and snap 6 traps (Spikes, Electric Ceiling, Wall Launcher, Sentry Turret, Cryo Pad, C4).",
	"Extraction & Offline Saves": "Extraction Run: 45-min timer before the Aether Storm expands. Call an Exfil Chopper and survive 45s to keep schematics & materials.\nDeath clears unextracted loot but ALWAYS keeps your 2 Insured Weapon slots.\nEndless Free-Roam: No storm timer; mega-forts save to disk across restarts.",
}

var input_tracker = null
var _seen_session_tips: Dictionary = {}


func get_random_loading_tip() -> String:
	return LOADING_TIPS[randi() % LOADING_TIPS.size()]


func get_interaction_hint(action_label: String, action_name: String) -> String:
	var prompt: String = input_tracker.get_prompt(action_name) if input_tracker != null else "□"
	return "[%s] %s" % [prompt, action_label]


func trigger_contextual_tip(tip_id: String, force: bool = false) -> Dictionary:
	if not CONTEXTUAL_TIPS.has(tip_id):
		return {}
	if not force and _seen_session_tips.has(tip_id):
		return {}
	_seen_session_tips[tip_id] = true
	var raw: Dictionary = CONTEXTUAL_TIPS[tip_id]
	var title: String = str(raw["title"])
	var body: String = _format_placeholders(str(raw["body"]))
	if EventBus:
		EventBus.tip_requested.emit(tip_id, title, body)
	return {"id": tip_id, "title": title, "body": body}


func _format_placeholders(text: String) -> String:
	var out := text
	for action in ["melee", "build_mode", "craft_wheel", "plate_up", "interact", "tactical_map"]:
		var glyph: String = input_tracker.get_prompt(action) if input_tracker != null else action
		out = out.replace("{" + action + "}", glyph)
	return out
