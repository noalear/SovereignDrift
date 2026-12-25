## Bus -- the one signal bus of Sovereign Drift II (autoload "Bus").
##
## Core emits these; modules (fleet, fx, audio, story, ui) listen and may
## emit the ones marked (module).  Nothing here holds state.
extends Node

# -- match life cycle ------------------------------------------------------
## A world exists and its scenario has been set up (units are spawned).
signal world_ready(world)
signal match_started(world)
## winner_team_id is -1 for a draw.  reason is a short player-facing line.
signal match_ended(winner_team_id, reason)
signal world_closing(world)
signal paused_changed(paused)
signal speed_changed(speed)
## End of every sim step (30 per second at speed 1).  For module logic that
## must advance with the sim clock (research, regen, docked ships).
signal sim_tick(world, dt)

# -- units -----------------------------------------------------------------
signal unit_spawned(unit)
signal unit_destroyed(unit, killer)
## amount is hull points lost.  attacker may be null.
signal unit_damaged(unit, amount, attacker)
## At most once per ~8 s per unit: a player-facing "under attack" cue.
signal under_attack(unit, attacker)
signal unit_promoted(unit, rank)
signal unit_captured(unit, old_team_id)            # (module)
signal unit_docked(unit, carrier)                  # (module)
signal unit_launched(unit, carrier)                # (module)

# -- hyperspace (see SD2Hyperspace) ------------------------------------------
signal hyperspace_charge(unit, dest)
signal hyperspace_out(unit, from_pos, dest)
signal hyperspace_in(unit, pos)
signal hyperspace_aborted(unit)

# -- combat ----------------------------------------------------------------
## weapon is the weapon def Dictionary (see docs/SD2_ARCHITECTURE.md).
## Fired for every shot, beam or projectile.
signal shot_fired(weapon, from_unit, from_pos, target_unit, target_pos)
## A shot landed (pos is the impact point).
signal shot_hit(weapon, pos, target_unit)

# -- orders, selection, camera --------------------------------------------
## order is {type, pos, target, ...}; units is the Array it went to.
signal order_issued(units, order)
signal selection_changed(units)
signal group_assigned(index, units)
signal sensors_toggled(on)
signal camera_focus_requested(pos)
signal move_mode_changed(on)

# -- economy, production, research ----------------------------------------
signal resources_changed(team_id, amount)
signal build_queued(builder, def_id)
signal build_finished(builder, unit)
signal build_cancelled(builder, def_id)
signal build_refused(builder, def_id, reason)
signal research_started(team_id, tech_id)          # (module)
signal research_finished(team_id, tech_id)         # (module)
signal resource_depleted(resource)                 # (module)

# -- player-facing messages -------------------------------------------------
## kind: "info", "good", "warn", "bad".  pos may be null (no place).
signal notify(text, kind, pos)
## Story/tutorial speech: speaker id, subtitle text, clip path or "".
signal speech(speaker, text, clip)                 # (module)
signal objectives_changed(objectives)              # (module)

# -- save / load -----------------------------------------------------------
## Modules add their state under data["modules"][name] on saving and read
## it back on loaded.
signal saving(data)
signal loaded(data)
