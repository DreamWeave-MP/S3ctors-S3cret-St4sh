# H3UI parity report

Engine: https://gitlab.com/OursCodeur/openmw.git at c5e5a9a6362c35512823884753d2d5284af204fa.

Windows and rectangles are in pixels, width x height at left,top. A window is placed in the
capture; a region is placed in its window. Masked pixels are not compared.

| Layout | Group | Status | Window | Compared | Differing | Largest differing regions |
| --- | --- | --- | --- | ---: | ---: | --- |
| inventory_window | main | diffed | 864x410 at 28,583 | 315020 | 50387 | 864x410 at 0,0 (34804 px); 666x328 at 183,66 (3504 px); 31x111 at 61,251 (1710 px); 28x114 at 97,251 (1706 px); 318x23 at 531,36 (1348 px); and 21 more |
| inventory_tabs | main | not captured: not in this run |  |  |  |  |
| stats_window | main | diffed | 820x486 at 28,16 | 398520 | 62082 | 820x486 at 0,0 (35596 px); 130x54 at 234,40 (6935 px); 18x412 at 781,40 (6064 px); 427x436 at 376,36 (3436 px); 352x296 at 16,176 (2576 px); and 101 more |
| spell_window | main | diffed | 691x550 at 1209,421 | 380050 | 43205 | 691x550 at 0,0 (32040 px); 659x440 at 16,66 (4380 px); 659x23 at 16,36 (2926 px); 588x23 at 16,513 (2428 px); 68x23 at 607,513 (693 px); and 15 more |
| map_window | main | not captured: not in this run |  |  |  |  |
| container_window | main | diffed | 748x410 at 940,583 | 306680 | 39549 | 748x410 at 0,0 (31432 px); 723x335 at 13,33 (4216 px); 42x126 at 16,36 (1110 px); 86x24 at 585,375 (950 px); 61x24 at 675,375 (706 px); and 28 more |
| companion_window | main | not captured: not in this run |  |  |  |  |
| trade_window | main | not captured: not in this run |  |  |  |  |
| dialogue_window | dialogue | diffed | 1344x486 at 288,540 | 179424 | 65829 | 1344x486 at 0,0 (52740 px); 1137x434 at 16,36 (6268 px); 166x381 at 1162,59 (2490 px); 166x23 at 1162,447 (1800 px); 166x18 at 1162,36 (1627 px); and 2 more |
| journal | dialogue | not captured: not in this run |  |  |  |  |
| book | dialogue | not captured: not in this run |  |  |  |  |
| scroll | dialogue | not captured: not in this run |  |  |  |  |
| persuasion_dialog | dialogue | not captured: not in this run |  |  |  |  |
| edit_note | dialogue | not captured: not in this run |  |  |  |  |
| text_input | dialogue | diffed | 320x97 at 800,491 | 22040 | 3981 | 320x97 at 0,0 (3272 px); 49x24 at 261,64 (692 px); 5x8 at 287,73 (17 px) |
| alchemy_window | services | not captured: not in this run |  |  |  |  |
| enchanting_dialog | services | not captured: not in this run |  |  |  |  |
| spellcreation_dialog | services | not captured: not in this run |  |  |  |  |
| edit_effect | services | not captured: not in this run |  |  |  |  |
| spell_buying_window | services | not captured: not in this run |  |  |  |  |
| merchantrepair | services | not captured: not in this run |  |  |  |  |
| repair | services | not captured: not in this run |  |  |  |  |
| recharge_dialog | services | not captured: not in this run |  |  |  |  |
| trainingwindow | services | not captured: not in this run |  |  |  |  |
| travel_window | services | not captured: not in this run |  |  |  |  |
| itemselection_dialog | services | not captured: not in this run |  |  |  |  |
| magicselection_dialog | services | not captured: not in this run |  |  |  |  |
| count_window | services | diffed | 320x128 at 800,476 | 38560 | 11334 | 298x18 at 11,71 (5364 px); 320x128 at 0,0 (3520 px); 71x24 at 151,97 (1075 px); 50x24 at 98,97 (784 px); 11x14 at 16,44 (97 px); and 12 more |
| chargen_race | chargen | not captured: not in this run |  |  |  |  |
| chargen_class | chargen | not captured: not in this run |  |  |  |  |
| chargen_class_description | chargen | not captured: not in this run |  |  |  |  |
| chargen_create_class | chargen | not captured: not in this run |  |  |  |  |
| chargen_generate_class_result | chargen | not captured: not in this run |  |  |  |  |
| chargen_birth | chargen | not captured: not in this run |  |  |  |  |
| chargen_review | chargen | not captured: not in this run |  |  |  |  |
| chargen_select_attribute | chargen | not captured: not in this run |  |  |  |  |
| chargen_select_skill | chargen | not captured: not in this run |  |  |  |  |
| chargen_select_specialization | chargen | not captured: not in this run |  |  |  |  |
| levelup_dialog | chargen | not captured: not in this run |  |  |  |  |
| mainmenu | system | not captured: not in this run |  |  |  |  |
| settings_window | system | not captured: not in this run |  |  |  |  |
| savegame_dialog | system | not captured: not in this run |  |  |  |  |
| loading_screen | system | not captured: not in this run |  |  |  |  |
| wait_dialog | system | diffed | 380x146 at 770,467 | 55480 | 11311 | 380x146 at 0,0 (4144 px); 320x18 at 30,84 (1726 px); 70x24 at 298,110 (827 px); 62x24 at 232,110 (750 px); 33x14 at 148,12 (269 px); and 67 more |
| wait_dialog_progressbar | system | not captured: not in this run |  |  |  |  |
| jail_screen | system | not captured: not in this run |  |  |  |  |
| confirmation_dialog | system | diffed | 154x76 at 883,502 | 11704 | 4088 | 154x76 at 0,0 (1912 px); 88x14 at 53,13 (603 px); 47x24 at 81,39 (588 px); 48x24 at 25,39 (581 px); 34x14 at 13,13 (245 px); and 3 more |
| messagebox | system | diffed | 320x36 at 800,996 | 11520 | 3176 | 320x36 at 0,0 (1408 px); 68x12 at 239,12 (397 px); 51x10 at 142,16 (342 px); 48x13 at 58,13 (297 px); 20x13 at 31,11 (183 px); and 5 more |
| interactive_messagebox | system | diffed | 387x78 at 766,501 | 30186 | 6592 | 387x78 at 0,0 (3794 px); 49x24 at 169,40 (727 px); 78x10 at 150,17 (464 px); 68x12 at 299,16 (397 px); 51x10 at 234,20 (342 px); and 6 more |
| interactive_messagebox_notransp | system | not captured: not in this run |  |  |  |  |
| infobox | system | diffed | 371x146 at 774,467 | 54166 | 17813 | 371x146 at 0,0 (4072 px); 339x24 at 16,80 (3364 px); 300x24 at 35,20 (3084 px); 311x24 at 30,50 (3060 px); 44x24 at 163,110 (666 px); and 79 more |
| hud | overlays | not captured: not in this run |  |  |  |  |
| tooltips | overlays | not captured: not in this run |  |  |  |  |
| quickkeys_menu | overlays | not captured: not in this run |  |  |  |  |
| quickkeys_menu_assign | overlays | not captured: not in this run |  |  |  |  |
| controllerbuttons | overlays | not captured: not in this run |  |  |  |  |
| screen_fader | overlays | not captured: not in this run |  |  |  |  |
| screen_fader_hit | overlays | not captured: not in this run |  |  |  |  |
| console | overlays | not captured: not in this run |  |  |  |  |
| debug_window | overlays | not captured: not in this run |  |  |  |  |
| postprocessor_hud | overlays | not captured: not in this run |  |  |  |  |

## Capture conditions

- apiRevision: 167
- content: builtin.omwscripts;morrowind.esm;tribunal.esm;bloodmoon.esm;h3lp yours3lf.esp;h3-parity.omwscripts;h3-parity-auto.omwscripts
- messageTimePerChar: 0.10000000149011612
- screen: 1920x1080
- settleSeconds: 0.5
- shotSeconds: 1
- windowsLayer: 1920x1080

## Problems in the run

- None.
