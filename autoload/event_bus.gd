extends Node

signal dialogue_requested(payload: Dictionary)
signal stage_motion(targets: Dictionary)
signal stage_cue(cue: Dictionary)
signal dialogue_started(payload: Dictionary)
signal dialogue_finished(meta: Dictionary)

signal path_action_menu_requested(target_info: Dictionary)
signal path_action_menu_closed()

signal interaction_target_changed(target_info: Dictionary)
signal room_transition_requested(target_room: String, target_spawn: String)
signal room_loaded(room_id: String)

signal item_received(id: String, quantity: int)
signal party_leveled(changes: Array[Dictionary])
signal toast_requested(message: String, accent_type: String)
signal state_changed()
signal journal_toggle_requested(default_tab: int)
signal skit_play_requested(skit_id: String)
signal audio_menu_requested()
signal footstep()
signal battle_music_changed(encounter_id: String)
signal sfx_requested(sfx_key: String, volume_db: float)

signal battle_requested(encounter_id: String)
signal battle_finished(battle: BattleEngine)
signal dialogue_id_requested(dialogue_id: String)

signal town_minute_changed(minute: int)
signal shop_transaction_completed()
signal commission_changed()

signal save_menu_requested(loading: bool)
signal save_slot_requested(slot: int)
signal load_slot_requested(slot: int)
signal save_completed(slot: int)
signal new_journey_requested()
signal input_device_changed(gamepad: bool)
