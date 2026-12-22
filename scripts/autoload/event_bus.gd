extends Node
## Global typed signal hub decoupling combat, building, economy, contracts, and UI.

signal essence_changed(new_amount: int)
signal materials_changed(materials: Dictionary)
signal zone_changed(zone_tier: int, poi_name: String)
signal contract_updated(state: Dictionary)
signal tip_requested(tip_id: String, title: String, body: String)
signal input_mode_changed(is_controller: bool)
signal weapon_fired(weapon_id: String, ammo_in_mag: int, reserve: int)
signal weapon_updated(weapon_state: Dictionary)
signal player_damaged(hp: float, armor: float)
signal player_killed_zombie(variant_id: String, is_crit: bool, zone_tier: int)
signal hitmarker_triggered(hit_type: String)
signal exfil_state_changed(state: String, time_left: float)
signal build_mode_changed(active: bool, piece_type: String, material_tier: int)
signal ability_charge_changed(charge_ratio: float, ability_id: String)
signal perks_changed(active_perks: Array)
signal storm_updated(storm_radius: float, match_time_left: float)
