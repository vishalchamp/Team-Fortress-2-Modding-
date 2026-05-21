# Phase 2 - Backend API

## Goal
Provide an API layer that receives/parses match data and powers the dashboard.

## Included Stack

- Python
- FastAPI
- Uvicorn
- OpenPyXL

## API Endpoints

```text
GET /api/dashboard
GET /api/players
GET /api/player/{steam_id}
GET /api/match
GET /api/tournament
GET /api/export/excel
```

## Future Database Tables

```text
players
matches
player_match_stats
teams
tournaments
tournament_matches
player_relationships
rivalries
awards
```

## Excel Export
The current version generates a styled `.xlsx` report using OpenPyXL.
