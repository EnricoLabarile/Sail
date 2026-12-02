class_name ItemData
extends Resource
## ONE KIND OF ITEM: what it's called, its picture, its prices and its rules. Each kind is a .tres file in
## Assets/Inventory/items/ (fish.tres, bomb.tres…). (In Unreal: a Data Asset.)
## The Inventory reads every file in that folder when the game starts, so a new kind of item is just a new .tres
## there (right-click the folder → New Resource → ItemData), no code. A store sells the ones picked in its
## Inspector (store.gd, for_sale).

@export var id := ""                  # the name the code uses for it ("fish", "bomb"…): must be unique
@export var display_name := ""        # the name the player reads (at the store)
@export var icon: Texture2D           # its picture in the logbook and at the store
@export var buy_price := 0            # coins a merchant asks for one (0 = no merchant sells it)
@export var sell_price := 0           # coins a merchant pays for one of yours (0 = merchants don't buy it)
@export var stackable := false        # true: they pile up in ONE slot of the hold, with their number on it
@export var equippable := false       # true: it can be put in hand for the interaction button (a tap on its slot in the logbook)
## Put in hand by itself whenever one comes aboard, if nothing is in hand yet.
@export var equip_on_pickup := false
## Coins, not a thing for the hold (Enrico, Nov 2026: coins.tres): picked up, they go into the purse (a pickup's `count`
## = how many coins) and take no slot. Used to drop coins on the water like any other pickup (the castaway's reward).
@export var to_purse := false
## Ink, not a thing for the hold (Enrico, Dec 2026: ink.tres): picked up, it fills the ink bar (a pickup's `count` =
## how much ink; fog.gd add_ink) and takes no slot. Charting the fog costs ink.
@export var to_ink := false
## Its own sound when it's put in hand (Enrico: each thing a different one, to tell them apart); empty = none.
## Sfx.equip plays it (Assets/SFX/equip_*.ogg, made by art_src/audio/make_equip.py).
@export var equip_sound: AudioStream
