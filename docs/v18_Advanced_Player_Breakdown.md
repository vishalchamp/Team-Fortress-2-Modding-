# v18 Advanced Player Breakdown

## What is now tracked by the plugin

The plugin now exports extra scoreboard-style fields when the Source engine events are available:

- kills
- deaths
- assists
- damage
- healing
- captures
- defenses / blocked captures
- destructions
- dominations
- revenges
- invulns / Uber-style invulnerability events when available
- teleports / teleporter usage when available
- backstabs
- sentry kills inferred from sentry/weapon event strings
- sentry builds
- dispenser builds
- teleporter builds

## Class breakdown

Each player now exports an overall player object plus `class_breakdown`.

Example:

```json
{
  "name": "Vishal",
  "worthy_score": 76.4,
  "class_breakdown": [
    { "class": "Heavy", "kills": 10, "damage": 3200 },
    { "class": "Sniper", "headshots": 4, "damage": 1500 },
    { "class": "Engineer", "sentry_kills": 5, "teleporter_uses": 12 }
  ]
}
```

The web UI shows this as:

`+ Vishal (Overall Score)`

Clicking `+` reveals classes. Engineer rows reveal sentry kills, teleports, and buildings.

## Important limitation

Some TF2 scoreboard values are direct events, while some are inferred from combat/object events. Accuracy and shots fired are still limited because TF2 does not expose clean shots-fired events for every weapon type through basic SourceMod events.
