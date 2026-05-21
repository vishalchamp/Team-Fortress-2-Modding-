# TF2 StatForge v17 Network Root Sync

Use two TF2 root network paths, not separate Daily/Tournament paths.

Each root should look like:

```text
\\serverA\share\tf2
├── daily
├── tournament
└── data
```

And optional second root:

```text
\\serverB\share\tf2
├── daily
├── tournament
└── data
```

## Auto-load

On website launch, the backend checks the available network roots. It imports JSON from:

- `<root>/daily`
- `<root>/tournament`
- `<root>/data/active_tournament.json`

## Bidirectional sync

If both root paths are available on one user's machine, StatForge copies newer JSON files both ways:

- Root A daily ↔ Root B daily
- Root A tournament ↔ Root B tournament
- Root A data ↔ Root B data

This helps users who only have access to one network path still see the same data after someone with access to both paths opens/scans StatForge.

## Conflict rule

If the same filename exists in both roots, the newer modified file wins. To reduce conflicts, plugin exports should use unique session/timestamp filenames.

## Tournament save

Creating a tournament now saves locally and also writes `active_tournament.json` into every available root's `data` folder.
