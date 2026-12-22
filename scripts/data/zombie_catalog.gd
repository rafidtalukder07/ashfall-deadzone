class_name ZombieCatalog
extends RefCounted
## 10 zombie variants + Zone III Abomination Boss with zone spawn weights and behaviors.

const VARIANTS: Dictionary = {
	"shambler": {
		"name": "Shambler", "hp": 110.0, "armor": 0.0, "speed": 3.4, "damage": 22.0,
		"wall_dps": 18.0, "essence": 100, "can_hit_elevated": false, "ranged": false,
		"scale": Vector3(0.95, 1.85, 0.95), "color": Color(0.36, 0.42, 0.34), "eye_color": Color(0.95, 0.72, 0.15),
	},
	"sprinter": {
		"name": "Sprinter", "hp": 95.0, "armor": 0.0, "speed": 6.4, "damage": 26.0,
		"wall_dps": 20.0, "essence": 130, "can_hit_elevated": false, "ranged": false,
		"scale": Vector3(0.82, 1.78, 0.82), "color": Color(0.45, 0.32, 0.30), "eye_color": Color(1.0, 0.22, 0.12),
	},
	"crawler": {
		"name": "Crawler", "hp": 75.0, "armor": 0.0, "speed": 2.8, "damage": 18.0,
		"wall_dps": 14.0, "essence": 90, "can_hit_elevated": false, "ranged": false,
		"scale": Vector3(0.9, 0.72, 1.2), "color": Color(0.30, 0.34, 0.28), "eye_color": Color(0.9, 0.55, 0.12),
	},
	"armored_riot": {
		"name": "Armored Riot", "hp": 180.0, "armor": 160.0, "speed": 3.9, "damage": 30.0,
		"wall_dps": 28.0, "essence": 200, "can_hit_elevated": false, "ranged": false,
		"scale": Vector3(1.12, 1.95, 1.12), "color": Color(0.18, 0.22, 0.28), "eye_color": Color(0.95, 0.32, 0.18),
	},
	"acid_spitter": {
		"name": "Acid Spitter", "hp": 140.0, "armor": 0.0, "speed": 4.2, "damage": 28.0,
		"wall_dps": 22.0, "essence": 220, "can_hit_elevated": true, "ranged": true, "range": 28.0,
		"scale": Vector3(0.92, 1.88, 0.92), "color": Color(0.28, 0.56, 0.22), "eye_color": Color(0.45, 1.0, 0.22),
	},
	"bloater": {
		"name": "Toxic Bloater", "hp": 220.0, "armor": 0.0, "speed": 2.9, "damage": 34.0,
		"wall_dps": 40.0, "essence": 240, "can_hit_elevated": false, "ranged": false,
		"explodes_on_death": true, "blast_radius": 5.5, "blast_damage": 65.0,
		"scale": Vector3(1.45, 2.0, 1.45), "color": Color(0.48, 0.52, 0.24), "eye_color": Color(0.88, 1.0, 0.25),
	},
	"shield_brute": {
		"name": "Shield Brute", "hp": 360.0, "armor": 220.0, "speed": 3.5, "damage": 45.0,
		"wall_dps": 85.0, "essence": 350, "can_hit_elevated": false, "ranged": false,
		"frontal_mitigation": 0.5,
		"scale": Vector3(1.38, 2.25, 1.38), "color": Color(0.25, 0.24, 0.27), "eye_color": Color(1.0, 0.42, 0.12),
	},
	"stalker_mimic": {
		"name": "Stalker Mimic", "hp": 320.0, "armor": 40.0, "speed": 6.8, "damage": 42.0,
		"wall_dps": 45.0, "essence": 400, "can_hit_elevated": false, "ranged": false,
		"scale": Vector3(1.05, 2.15, 1.05), "color": Color(0.24, 0.14, 0.30), "eye_color": Color(0.82, 0.25, 1.0),
	},
	"heavy_mangler": {
		"name": "Heavy Mangler", "hp": 520.0, "armor": 260.0, "speed": 4.1, "damage": 52.0,
		"wall_dps": 90.0, "essence": 500, "can_hit_elevated": true, "ranged": true, "range": 34.0,
		"scale": Vector3(1.42, 2.35, 1.42), "color": Color(0.36, 0.20, 0.16), "eye_color": Color(1.0, 0.55, 0.08),
	},
	"aether_disciple": {
		"name": "Aether Disciple", "hp": 460.0, "armor": 80.0, "speed": 5.2, "damage": 38.0,
		"wall_dps": 35.0, "essence": 550, "can_hit_elevated": true, "ranged": true, "range": 30.0,
		"buffs_nearby": true,
		"scale": Vector3(1.0, 2.30, 1.0), "color": Color(0.18, 0.16, 0.36), "eye_color": Color(0.35, 0.88, 1.0),
	},
	"abomination_boss": {
		"name": "The Abomination", "hp": 4500.0, "armor": 1200.0, "speed": 5.0, "damage": 75.0,
		"wall_dps": 220.0, "essence": 4500, "can_hit_elevated": true, "ranged": true, "range": 42.0,
		"is_boss": true,
		"scale": Vector3(2.8, 3.1, 3.2), "color": Color(0.26, 0.10, 0.16), "eye_color": Color(0.95, 0.12, 0.95),
	},
}


static func get_zone_spawn_table(zone_tier: int) -> Array[Dictionary]:
	match clampi(zone_tier, 1, 3):
		1:
			return [
				{"id": "shambler", "weight": 55},
				{"id": "crawler", "weight": 15},
				{"id": "sprinter", "weight": 14},
				{"id": "armored_riot", "weight": 10},
				{"id": "bloater", "weight": 6},
			]
		2:
			return [
				{"id": "shambler", "weight": 18},
				{"id": "sprinter", "weight": 26},
				{"id": "armored_riot", "weight": 18},
				{"id": "acid_spitter", "weight": 12},
				{"id": "bloater", "weight": 10},
				{"id": "shield_brute", "weight": 8},
				{"id": "heavy_mangler", "weight": 8},
			]
		_:
			return [
				{"id": "sprinter", "weight": 24},
				{"id": "armored_riot", "weight": 16},
				{"id": "acid_spitter", "weight": 12},
				{"id": "shield_brute", "weight": 12},
				{"id": "stalker_mimic", "weight": 12},
				{"id": "heavy_mangler", "weight": 12},
				{"id": "aether_disciple", "weight": 12},
			]


static func get_zone_hp_multiplier(zone_tier: int) -> float:
	match clampi(zone_tier, 1, 3):
		1: return 1.0
		2: return 2.6
		_: return 6.0
