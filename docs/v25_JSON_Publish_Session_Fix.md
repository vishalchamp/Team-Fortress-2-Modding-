# v25 JSON Publish + Session Fix

This patch fixes two issues seen during client-hosted testing:

1. Invalid JSON while uploading live files.
   - The plugin now writes to `.tmp` first and publishes the finished file by renaming temp -> JSON.
   - The previous v22 rename order was not compatible with the tested TF2/SourceMod setup and could leave `.tmp` files.

2. New map continuing the same JSON session.
   - On map end/plugin end, the session is finalized and closed.
   - A new map/client-hosted server session creates a new JSON file.
   - `mp_restartgame 1` stays inside the same session and should create/continue rounds, not create a new JSON file.

Expected plugin version:

```text
TF2 StatForge Daily Matches Exporter (0.16.0)
```

Install:

1. Copy `sourcemod_plugin/tf2_statforge.sp` to `tf/addons/sourcemod/scripting/`.
2. Compile it with `compile.exe`.
3. Copy compiled `tf2_statforge.smx` to `tf/addons/sourcemod/plugins/`.
4. In TF2 console:

```text
sm plugins reload tf2_statforge
sm plugins list
sm_statforge_status
```

Delete the old corrupted JSON files before testing this version.
