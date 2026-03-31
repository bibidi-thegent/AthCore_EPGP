# AthCore_EPGP - Athenaeum EPGP Loot System

EPGP (Effort Points / Gear Points) loot distribution system with standings, history, officer controls, and guild sync.

## Features

- **PR-sorted Standings** - Priority Ratio (EP / (Base GP + GP)) determines loot priority
- **Full History Log** - Timestamped record of every EP/GP award, decay, and reset
- **Officer Controls** - Award EP/GP to individuals, raid groups, or the entire guild
- **Weekly Decay** - Configurable percentage decay on all EP and GP values
- **Boss Kill Auto-EP** - Automatically awards EP to raid members on boss kills
- **Guild Sync** - Broadcasts standings to guild members via addon messages

## Slash Commands

- `/athepgp`, `/epgp`, or `/ep` - Toggle the EPGP window
- `/ath epgp` - Open via AthCore (if installed)

## GP Formula

```
GP = baseGP * 2^((itemLevel - standardIlvl) / denominator) * slotMultiplier
```

Default values: Base GP = 500, Standard iLvl = 639, Denominator = 13, Decay = 15%.

## Modular Design

Works standalone but gains unified minimap icon, shared theme, and window management when paired with **AthCore**.

Other modules: AthCore_Guild, AthCore_Chat, AthCore_BiS, AthCore_Stats, AthCore_Notes.

## Installation

1. Extract to `World of Warcraft/_retail_/Interface/AddOns/AthCore_EPGP/`
2. (Recommended) Install AthCore for the unified experience
3. Reload UI or restart WoW
