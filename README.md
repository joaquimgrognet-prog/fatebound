# Fatebound

Prototype 3D et 2D sous Godot 4.4 ou plus récent (testé avec 4.8), physique Jolt, rendu Forward+.

Ouvrir `project.godot` dans Godot, puis F5. Objectif : trouver 3 éclats sur l'île, franchir le
portail, trouver 3 éclats dans la crypte, puis ressortir. La liste à droite coche chaque fonction essayée.

- ZQSD ou flèches : bouger ; Espace : sauter ; souris ou A / E : caméra
- Clic ou F : lancer un sort ; 1 2 3 : Feu, Glace, Foudre
- Tab : 2D / 3D ; H : horde ; N : jour / nuit ; P : chemins de l'IA
- R : recommencer ; F1 : aide ; F2 : qualité graphique (légère, élevée, cinéma)

Test automatique : `godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd`

`tools/make_textures.py` régénère les matières. `tools/trailer/` contient la mise en scène du
trailer (pas encore calculé) ; ses scripts ont des chemins à adapter.
