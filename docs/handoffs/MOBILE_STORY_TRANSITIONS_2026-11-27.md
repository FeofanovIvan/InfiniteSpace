# Сюжетные маршруты MIKA

Маршруты сохраняют нативный полёт и авторские точки переходов. Таблица ниже перечисляет сохранённые фазы из StoryProgress и места входа в них через вызовы в Main. Числовой порядок соответствует реестру контрольных точек. Условные развилки, повторное прохождение и восстановление входят в нужную фазу по своим условиям.

| Глава | Контрольный маршрут |
| --- | --- |
| CH01 · Млечный Путь | Пролог → червоточина → Земля → симулятор → посадка и пазл → полёт к Марсу → топливо и марсианская миссия → Баббл → станция и список покупок → LMC |
| CH02 · LMC | Талос и Fungal Paths → Молли и Grow Little Tree → станция и Catch Sunbeam → SMC |
| CH03 · SMC | Океа и Solution Lab → Цела и кристаллы → Лотус и Molecule Builder → галактика Барнарда |
| CH04 · Барнард | Перехват и сопровождение пиратами → станция и Pizza Fractions → побег → Археон и окаменелости → Руна и Evolution → Андромеда |
| CH05 · Андромеда | Гравитационная посадка → магнитные существа и Gravity Pinball → станция, Roll the Ball и Electric Pulses → Треугольник |
| CH06 · Треугольник | Лентис и Neural Math → станция последних врат → `m33_gate_rebus` → `m33_gate_exit_panels` → `m33_gate_transfer` → `m33_crossroads_arrived` |
| CH07 · Перекрёсток | Прибытие → Живой мир → комикс и предложение выбора |
| CH08 · Концовка 1 | `crossroads_ending1_panels` → экран завершения → `crossroads_ending1_returned`, Лентис с Микой |
| CH08 · Концовка 2 | `crossroads_ending2_panels` → `crossroads_ending2_note` → `crossroads_ending2_draw` → подтверждение и PNG → `crossroads_ending2_returned`, Лентис с друзьями |

Ребус, начисление одного кристалла при наличии места в баке, защита от повторного колбэка и переход на Перекрёсток проверены на шести языках в изолированной игре. Обе концовки подтверждены по реальным обработчикам выбора, завершения и сохранения. В тесте результат комикса передавался в Main напрямую. Полный игровой маршрут с прохождением каждого задания и перезапуском на каждой контрольной точке остаётся отдельной приёмкой.

## Индекс фаз

| № | Фаза | Вход из Main |
| ---: | --- | --- |
| 1 | `first_page` | [`_start_story_comic`](../../scripts/Main.gd#L1663) |
| 2 | `wormhole_panel` | [`_story_on_first_page_finished`](../../scripts/Main.gd#L1686), [`_story_resume`](../../scripts/Main.gd#L2128) |
| 3 | `flight_to_earth` | [`_begin_story_space_flight`](../../scripts/Main.gd#L3927) |
| 4 | `earth_view_panels` | [`_story_show_earth_view_panels`](../../scripts/Main.gd#L1850) |
| 5 | `await_simulator_card` | [`_story_offer_simulator`](../../scripts/Main.gd#L1863) |
| 6 | `inside_simulator` | [`_on_story_simulator_card_requested`](../../scripts/Main.gd#L1892) |
| 7 | `after_simulator` | Условный или сохранённый переход |
| 8 | `navigation_open` | Условный или сохранённый переход |
| 9 | `navigation_earth` | [`_story_navigation_catalog_opened`](../../scripts/Main.gd#L1994) |
| 10 | `navigation_selected` | [`_on_target_selected`](../../scripts/Main.gd#L1258), [`_story_resume`](../../scripts/Main.gd#L2143) |
| 11 | `earth_landing_panels` | [`_story_resume`](../../scripts/Main.gd#L2153), [`_begin_planet_landing`](../../scripts/Main.gd#L4253) |
| 12 | `earth_puzzle` | Условный или сохранённый переход |
| 13 | `earth_after_puzzle_panels` | [`_story_resume`](../../scripts/Main.gd#L2159), [`_story_earth_puzzle_solved`](../../scripts/Main.gd#L3755) |
| 14 | `earth_launch` | [`_story_show_earth_hub`](../../scripts/Main.gd#L2517) |
| 15 | `earth_departure_panels` | [`_story_resume`](../../scripts/Main.gd#L2168), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4328) |
| 16 | `earth_departed` | [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4369) |
| 17 | `mars_navigation_open` | Условный или сохранённый переход |
| 18 | `mars_navigation_target` | [`_story_navigation_catalog_opened`](../../scripts/Main.gd#L1998) |
| 19 | `mars_navigation_selected` | [`_on_target_selected`](../../scripts/Main.gd#L1262) |
| 20 | `mars_asteroid_approach` | [`_story_update_mars_asteroid`](../../scripts/Main.gd#L2008) |
| 21 | `mars_asteroid_stun` | [`_story_begin_mars_asteroid_stun`](../../scripts/Main.gd#L2018) |
| 22 | `mars_fuel_collect` | [`_story_show_mars_fuel_hand`](../../scripts/Main.gd#L2050) |
| 23 | `mars_fuel_absorbing` | [`_on_action_requested`](../../scripts/Main.gd#L1431) |
| 24 | `mars_navigation_resume` | [`_story_finish_mars_fuel_capture`](../../scripts/Main.gd#L2079), [`_story_resume`](../../scripts/Main.gd#L2202) |
| 25 | `mars_arrived` | Условный или сохранённый переход |
| 26 | `mars_arrival_panels` | [`_story_resume`](../../scripts/Main.gd#L2207), [`_begin_planet_landing`](../../scripts/Main.gd#L4257) |
| 27 | `mars_word_trace` | Условный или сохранённый переход |
| 28 | `mars_word_done` | Условный или сохранённый переход |
| 29 | `mars_story_after_word_panels` | [`_story_show_mars_after_word`](../../scripts/Main.gd#L3701) |
| 30 | `mars_launch` | Условный или сохранённый переход |
| 31 | `mars_departure_panels` | [`_story_show_mars_departure_panels`](../../scripts/Main.gd#L3714) |
| 32 | `mars_departed` | [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4372) |
| 33 | `free_prologue_complete` | [`_story_begin_free_prologue_flight`](../../scripts/Main.gd#L3723) |
| 34 | `station_arrival_panels` | [`_story_resume`](../../scripts/Main.gd#L2230), [`_begin_planet_landing`](../../scripts/Main.gd#L4262) |
| 35 | `station_hub_list` | Условный или сохранённый переход |
| 36 | `station_hub_launch` | [`_story_show_station_hub`](../../scripts/Main.gd#L2569) |
| 37 | `station_map_lmc` | [`_story_begin_lmc_map_lesson`](../../scripts/Main.gd#L2762) |
| 38 | `station_warp_out` | [`_on_galaxy_travel_requested`](../../scripts/Main.gd#L988) |
| 39 | `station_final_panel` | [`_advance_warp`](../../scripts/Main.gd#L1120), [`_story_resume`](../../scripts/Main.gd#L2249) |
| 40 | `lmc_arrived` | [`_story_restore_after_lmc_jump`](../../scripts/Main.gd#L2792) |
| 41 | `talos_arrival_panels` | [`_story_show_talos_arrival_panels`](../../scripts/Main.gd#L2591) |
| 42 | `talos_hub_maze` | Условный или сохранённый переход |
| 43 | `talos_hub_launch` | [`_story_show_talos_hub`](../../scripts/Main.gd#L2604) |
| 44 | `talos_departure_panel` | [`_story_resume`](../../scripts/Main.gd#L2265), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4340) |
| 45 | `talos_departed` | [`_story_resume`](../../scripts/Main.gd#L2267), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4377) |
| 46 | `molly_arrival_panels` | [`_story_show_molly_arrival_panels`](../../scripts/Main.gd#L2636) |
| 47 | `molly_hub_tree` | Условный или сохранённый переход |
| 48 | `molly_final_panel` | [`_story_resume`](../../scripts/Main.gd#L2283), [`_story_molly_tree_solved`](../../scripts/Main.gd#L2675) |
| 49 | `molly_hub_launch` | [`_story_show_molly_hub`](../../scripts/Main.gd#L2650) |
| 50 | `molly_departed` | [`_story_resume`](../../scripts/Main.gd#L2287), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4380) |
| 51 | `lmc_station_arrival_panels` | [`_story_show_lmc_station_arrival_panels`](../../scripts/Main.gd#L2681) |
| 52 | `lmc_station_hub_sunbeam` | Условный или сохранённый переход |
| 53 | `lmc_station_hub_launch` | [`_story_show_lmc_station_hub`](../../scripts/Main.gd#L2695) |
| 54 | `lmc_station_departed` | [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4383) |
| 55 | `lmc_station_map_smc` | [`_story_begin_smc_map_hint`](../../scripts/Main.gd#L2808) |
| 56 | `lmc_station_warp_smc` | [`_on_galaxy_travel_requested`](../../scripts/Main.gd#L992) |
| 57 | `smc_arrived` | [`_story_arrive_smc`](../../scripts/Main.gd#L2829), [`_story_finish_smc_arrival_intro`](../../scripts/Main.gd#L2847) |
| 58 | `smc_intro_panels` | [`_story_arrive_smc`](../../scripts/Main.gd#L2838) |
| 59 | `okea_arrival_panels` | [`_story_show_okea_arrival_panels`](../../scripts/Main.gd#L2862) |
| 60 | `okea_hub_lab` | Условный или сохранённый переход |
| 61 | `okea_after_lab_panels` | [`_story_resume`](../../scripts/Main.gd#L2323), [`_story_okea_solutions_solved`](../../scripts/Main.gd#L2896) |
| 62 | `okea_hub_launch` | [`_story_show_okea_hub`](../../scripts/Main.gd#L2872) |
| 63 | `okea_departure_panel` | [`_story_resume`](../../scripts/Main.gd#L2329), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4344) |
| 64 | `okea_departed` | [`_story_restore_after_okea_launch`](../../scripts/Main.gd#L2903), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4386) |
| 65 | `cela_arrival_panels` | [`_story_show_cela_arrival_panels`](../../scripts/Main.gd#L2919) |
| 66 | `cela_hub_crystals` | Условный или сохранённый переход |
| 67 | `cela_after_crystals_panels` | [`_story_resume`](../../scripts/Main.gd#L2346), [`_story_cela_crystals_solved`](../../scripts/Main.gd#L2950) |
| 68 | `cela_bubble_panels` | [`_story_on_panels_finished`](../../scripts/Main.gd#L1778), [`_story_resume`](../../scripts/Main.gd#L2350) |
| 69 | `cela_hub_launch` | [`_story_show_cela_hub`](../../scripts/Main.gd#L2928) |
| 70 | `cela_departed` | [`_story_restore_after_cela_launch`](../../scripts/Main.gd#L2955), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4389) |
| 71 | `lotus_arrival_panels` | [`_story_show_lotus_arrival_panels`](../../scripts/Main.gd#L2972) |
| 72 | `lotus_hub_molecule` | Условный или сохранённый переход |
| 73 | `lotus_after_molecule_panels` | [`_story_resume`](../../scripts/Main.gd#L2369), [`_story_lotus_water_solved`](../../scripts/Main.gd#L3003) |
| 74 | `lotus_hub_launch` | [`_story_show_lotus_hub`](../../scripts/Main.gd#L2981) |
| 75 | `lotus_departure_panel` | [`_story_resume`](../../scripts/Main.gd#L2373) |
| 76 | `lotus_map_barnard` | [`_story_begin_barnard_map_hint`](../../scripts/Main.gd#L3016) |
| 77 | `lotus_warp_barnard` | [`_on_galaxy_travel_requested`](../../scripts/Main.gd#L996) |
| 78 | `barnard_arrived` | [`_story_arrive_barnard`](../../scripts/Main.gd#L3038) |
| 79 | `barnard_prearrival_panels` | [`_advance_warp`](../../scripts/Main.gd#L1125), [`_story_resume`](../../scripts/Main.gd#L2381), [`_story_resume`](../../scripts/Main.gd#L2386) |
| 80 | `barnard_warp_resume` | [`_story_barnard_resume_warp_after_comic`](../../scripts/Main.gd#L3060) |
| 81 | `barnard_pirate_intercept` | [`_story_barnard_begin_interception`](../../scripts/Main.gd#L3080) |
| 82 | `barnard_threat_panels` | [`_story_resume`](../../scripts/Main.gd#L2390), [`_story_barnard_interception_completed`](../../scripts/Main.gd#L3103) |
| 83 | `barnard_pirate_escort` | [`_story_barnard_begin_pirate_escort`](../../scripts/Main.gd#L3112) |
| 84 | `barnard_pirate_landing` | [`_story_barnard_finish_pirate_landing`](../../scripts/Main.gd#L3182) |
| 85 | `barnard_station_panels` | [`_story_resume`](../../scripts/Main.gd#L2394), [`_story_advance_barnard_landing`](../../scripts/Main.gd#L3220) |
| 86 | `barnard_station_hub_pizza` | Условный или сохранённый переход |
| 87 | `barnard_escape_panel` | [`_story_resume`](../../scripts/Main.gd#L2398), [`_story_barnard_pizza_solved`](../../scripts/Main.gd#L3260) |
| 88 | `barnard_station_hub_launch` | [`_story_show_barnard_station_hub`](../../scripts/Main.gd#L3231) |
| 89 | `barnard_station_departed` | [`_story_barnard_restore_flight`](../../scripts/Main.gd#L3265) |
| 90 | `archeon_arrival_panels` | [`_story_resume`](../../scripts/Main.gd#L2406), [`_begin_planet_landing`](../../scripts/Main.gd#L4295) |
| 91 | `archeon_hub_fossils` | Условный или сохранённый переход |
| 92 | `archeon_after_fossils_panels` | [`_story_resume`](../../scripts/Main.gd#L2410), [`_story_archeon_fossils_solved`](../../scripts/Main.gd#L3309) |
| 93 | `archeon_hub_launch` | [`_story_show_archeon_hub`](../../scripts/Main.gd#L3286) |
| 94 | `archeon_departure_panels` | [`_story_resume`](../../scripts/Main.gd#L2416), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4348) |
| 95 | `archeon_departed` | [`_story_restore_after_archeon_launch`](../../scripts/Main.gd#L3314), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4407) |
| 96 | `runa_arrival_panels` | [`_story_resume`](../../scripts/Main.gd#L2422), [`_begin_planet_landing`](../../scripts/Main.gd#L4301) |
| 97 | `runa_hub_evolution` | Условный или сохранённый переход |
| 98 | `runa_after_evolution_panels` | [`_story_resume`](../../scripts/Main.gd#L2433), [`_story_runa_evolution_solved`](../../scripts/Main.gd#L3358) |
| 99 | `runa_hub_launch` | [`_story_show_runa_hub`](../../scripts/Main.gd#L3336) |
| 100 | `runa_departed` | [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4410) |
| 101 | `runa_map_andromeda` | [`_story_begin_andromeda_map_hint`](../../scripts/Main.gd#L3506) |
| 102 | `runa_warp_andromeda` | [`_on_galaxy_travel_requested`](../../scripts/Main.gd#L1000) |
| 103 | `m31_arrived` | [`_story_arrive_andromeda`](../../scripts/Main.gd#L3539) |
| 104 | `m31_opening_panels` | [`_story_arrive_andromeda`](../../scripts/Main.gd#L3541) |
| 105 | `m31_lost_drift` | [`_story_begin_andromeda_drift`](../../scripts/Main.gd#L3550) |
| 106 | `m31_gravity_reveal` | [`_story_advance_andromeda_cinematic`](../../scripts/Main.gd#L3617) |
| 107 | `m31_gravity_pull` | [`_story_begin_andromeda_pull`](../../scripts/Main.gd#L3572) |
| 108 | `m31_near_planet_panels` | [`_story_advance_andromeda_cinematic`](../../scripts/Main.gd#L3635), [`_story_advance_andromeda_cinematic`](../../scripts/Main.gd#L3638) |
| 109 | `m31_final_approach` | [`_story_resume_andromeda_final_approach`](../../scripts/Main.gd#L3587) |
| 110 | `m31_gravity_landing` | [`_story_begin_andromeda_native_landing`](../../scripts/Main.gd#L3673) |
| 111 | `m31_landing_reactions` | [`_story_resume`](../../scripts/Main.gd#L2443), [`_begin_planet_landing`](../../scripts/Main.gd#L4245) |
| 112 | `m31_before_pinball` | [`_story_on_panels_finished`](../../scripts/Main.gd#L1821) |
| 113 | `m31_pinball_preview` | Условный или сохранённый переход |
| 114 | `m31_hub_pinball` | Условный или сохранённый переход |
| 115 | `m31_after_pinball_panels` | [`_story_resume`](../../scripts/Main.gd#L2452), [`_story_m31_pinball_solved`](../../scripts/Main.gd#L3391) |
| 116 | `m31_hub_launch` | [`_story_show_m31_hub`](../../scripts/Main.gd#L3369) |
| 117 | `m31_departed` | [`_story_restore_after_m31_launch`](../../scripts/Main.gd#L3482), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4413) |
| 118 | `m31_station_intro_panels` | [`_story_resume`](../../scripts/Main.gd#L2460), [`_begin_planet_landing`](../../scripts/Main.gd#L4241) |
| 119 | `m31_station_hub_ball` | Условный или сохранённый переход |
| 120 | `m31_station_after_ball_panels` | [`_story_show_m31_after_ball`](../../scripts/Main.gd#L3430) |
| 121 | `m31_station_hub_pulses` | Условный или сохранённый переход |
| 122 | `m31_station_after_pulses_panels` | [`_story_resume`](../../scripts/Main.gd#L2472), [`_story_m31_pulses_solved`](../../scripts/Main.gd#L3441) |
| 123 | `m31_station_hub_launch` | Условный или сохранённый переход |
| 124 | `m31_station_departed` | [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4416) |
| 125 | `m31_map_triangulum` | [`_story_begin_triangulum_map_hint`](../../scripts/Main.gd#L3451) |
| 126 | `m31_warp_triangulum` | [`_on_galaxy_travel_requested`](../../scripts/Main.gd#L1004) |
| 127 | `m33_arrived` | [`_story_arrive_triangulum_preview`](../../scripts/Main.gd#L3472) |
| 128 | `m33_story_preview` | Условный или сохранённый переход |
| 129 | `m33_intro_panels` | [`_advance_warp`](../../scripts/Main.gd#L1131), [`_story_resume`](../../scripts/Main.gd#L2478) |
| 130 | `m33_to_lentis` | [`_story_resume`](../../scripts/Main.gd#L2480), [`_story_arrive_triangulum_preview`](../../scripts/Main.gd#L3475) |
| 131 | `m33_lentis_panels` | [`_story_resume`](../../scripts/Main.gd#L2484), [`_begin_planet_landing`](../../scripts/Main.gd#L4237) |
| 132 | `m33_hub_math` | Условный или сохранённый переход |
| 133 | `m33_after_math_panels` | [`_story_resume`](../../scripts/Main.gd#L2490), [`_ch06_math_solved`](../../scripts/Main.gd#L4633) |
| 134 | `m33_hub_launch` | [`_ch06_show_hub`](../../scripts/Main.gd#L4614) |
| 135 | `m33_departed` | [`_story_resume`](../../scripts/Main.gd#L2494), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4419), [`_on_planet_hub_flight_requested`](../../scripts/Main.gd#L4490) |
| 136 | `m33_station_arrived` | [`_ch06_start_gate_comic`](../../scripts/Main.gd#L4655) |
| 137 | `m33_gate_rebus` | [`_ch06_open_gate_rebus`](../../scripts/Main.gd#L4677) |
| 138 | `m33_gate_exit_panels` | [`_story_resume`](../../scripts/Main.gd#L2501), [`_ch06_gate_rebus_solved`](../../scripts/Main.gd#L4707) |
| 139 | `m33_gate_transfer` | [`_ch06_gate_transfer`](../../scripts/Main.gd#L4714) |
| 140 | `m33_crossroads_arrived` | [`_ch06_enter_crossroads`](../../scripts/Main.gd#L4760) |
| 141 | `crossroads_finale_panels` | [`_ch07_play_panels`](../../scripts/Main.gd#L4788) |
| 142 | `crossroads_finale_choice` | [`_ch07_open_choice`](../../scripts/Main.gd#L4810) |
| 143 | `crossroads_ending1_panels` | [`_ch08_play_ending_one`](../../scripts/Main.gd#L4860) |
| 144 | `crossroads_ending1_returned` | Условный или сохранённый переход |
| 145 | `crossroads_ending2_panels` | [`_ch08_play_ending_two`](../../scripts/Main.gd#L4934) |
| 146 | `crossroads_ending2_note` | [`_ch08_open_draw`](../../scripts/Main.gd#L4953) |
| 147 | `crossroads_ending2_draw` | [`_ch08_drawing_started`](../../scripts/Main.gd#L4973) |
| 148 | `crossroads_ending2_returned` | Условный или сохранённый переход |
