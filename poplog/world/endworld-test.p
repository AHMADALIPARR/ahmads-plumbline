;;; END-WORLD test: start, spawn, execute, then END-WORLD.
load 'world.p';
start_world();
spawn_demon('demon-e1', 100);
spawn_demon('demon-e2', 100);
execute_demon('demon-e1', 50);
'BEFORE END-WORLD demons:' =>
world_demons =>
end_world();
'AFTER END-WORLD demons:' =>
world_demons =>
'AFTER END-WORLD started:' =>
world_started =>
