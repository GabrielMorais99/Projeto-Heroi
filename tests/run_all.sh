#!/usr/bin/env sh
# Testes de regressão: cada script carrega scenes/main.tscn, injeta inputs e imprime medições.
# Uso (na raiz do projeto): sh tests/run_all.sh
for t in combo_test enemy_test layer_test tier0_test; do
	echo "== $t"
	godot --headless --path . -s "tests/$t.gd" 2>&1 | grep -E "\||check|arrasto|combo no|saiu|sem combo|tier|ERROR"
done
