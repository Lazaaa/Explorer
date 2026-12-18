<p align="center"><img src="images/icon.png" width="128" alt="Explorer icon"></p>

# Explorer

A World of Warcraft 1.12 addon for the **Emberveil** server. It shows the exploration areas (sub-zones) of a zone on the world map, for example Swamp of Sorrows → The Harborage. Each area gets its own colour, a sharp edge with a thin dark line, and its name. Areas you have already discovered disappear, so the map shows only what is left to explore.

## Install

Download the zip from [Releases](../../releases) and extract it into `Interface\AddOns` (it contains the `Explorer` folder).

## Use

- Switch on the world map (bottom right): `Explorer: on 9/11`. Click to turn it on or off; hover to see how many areas are still undiscovered.
- `/explorer` — on / off
- `/explorer explored` — also show discovered areas (grey)
- `/explorer names` — area names on / off
- `/explorer border` — sharp edge with a dark line, or a soft edge
- `/explorer alpha 10-90` — colour strength
- `/explorer debug` — list the areas the game reports as discovered

Note: the coloured area on the map is larger than the spot that triggers the discovery in game, so you may need to walk further in.

## Credits

Area data from pfUI's `pfMapOverlayData` and zone names from pfQuest (MIT, © Shagu). Made by Kharon. MIT License.
