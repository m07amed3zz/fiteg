# Anatomical muscle map

`male-muscle-map.svg` — from Open-Muscle-Map (https://github.com/PerspicaciousGuy/Open-Muscle-Map),
MIT License. One 1254×1254 drawing holding the front and the rear body, with 114
paths and a stable muscle id per region (`muscles.json` in that repo lists the
ids). Replaces the segmented mannequin the app ships today.

Not wired into the app yet: the paths have to be turned into Flutter `Path`
objects and the catalogue's 18 muscle codes mapped onto the map's ids.
