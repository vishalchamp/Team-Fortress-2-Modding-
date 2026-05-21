# Phase 01 - Client Hosted TF2 Exporter

## Important Workflow Change

This project now assumes you are launching the TF2 server from the TF2 client / listen-server workflow, not from a separate headless dedicated server.

That means:

- Only the host machine needs the SourceMod plugin or any match-log exporter.
- Other players do not install anything.
- The web dashboard can run on the same host machine.
- If the client-hosted TF2 setup cannot load SourceMod/MetaMod reliably, use the JSON/CSV manual import path instead.

## Recommended Data Flow

```text
Host TF2 Client / Listen Server
  ↓
Stats exporter on host machine only
  ↓
CSV or JSON match output
  ↓
TF2 StatForge web portal
  ↓
Excel report / Worthy Meter / Tournament board
```

## Who Gets the Plugin?

Only the host / server creator.

Players only need the TF2 game client and the server invite/IP.

## SourceMod Scaffold

`tf2_statforge.sp` is still included as a scaffold, but for listen-server workflows you may need to test if SourceMod can run correctly in your local host setup. If it cannot, keep the web app and feed it match JSON/CSV exports manually.
