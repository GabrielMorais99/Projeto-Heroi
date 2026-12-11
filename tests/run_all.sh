#!/usr/bin/env sh
# Testes de regressão: os scripts usam a cena principal ou uma arena de teste e imprimem medições.
# Uso (na raiz do projeto): sh tests/run_all.sh
set -eu
for t in combo_test enemy_test layer_test tier0_test boss_test teleport_test point_snap_test ready_combo_test comic_page_test survival_test glitch_layer_test blocks_layer_test wall_poster_test atmosphere_test world_outline_test manga_layer_test painted_ground_test painted_buildings_test painted_roofs_test graffiti_test enemy_pattern_test occurrence_test sword_test drone_test hero_look_test live_screen_test crowd_test street_life_test ambience_test cinematic_test feet_test locomotion_test hit_connect_test enemy_reaction_test whiff_body_test; do
	echo "== $t"
	output=$(godot --headless --path . -s "tests/$t.gd" -- --classic-snap 2>&1) || {
		printf '%s\n' "$output"
		exit 1
	}
	printf '%s\n' "$output"
	if printf '%s\n' "$output" | grep -Eq 'ERROR:|FALHOU'; then exit 1; fi
done
