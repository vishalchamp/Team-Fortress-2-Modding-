#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>

public Plugin myinfo =
{
    name = "TF2 StatForge Daily Matches Exporter",
    author = "TF2 StatForge",
    description = "Client-hosted TF2 session tracker with per-class aim, accuracy, headshot, class/team history, 64-player tracking, and winner inference.",
    version = "0.23.0",
    url = ""
};

#define MAX_TRACKED_CLIENTS 65
#define MAX_SESSION_ROUNDS 32
#define MAX_TF_CLASSES 10
#define EXPORT_ROOT "tf2_statforge"
#define EXPORT_DAILY "tf2_statforge/daily"

bool g_sessionActive = false;
bool g_roundActive = false;
bool g_roundSaved = false;
bool g_dirty = false;

int g_roundNumber = 0;
int g_savedRounds = 0;
int g_currentLiveSlot = -1;
int g_matchStartUnix = 0;
int g_sessionStartUnix = 0;

char g_sessionId[64];
char g_currentMap[64];
char g_liveFile[PLATFORM_MAX_PATH];
char g_currentWinner[32];

Handle g_snapshotTimer = null;

int g_kills[MAX_TRACKED_CLIENTS];
int g_deaths[MAX_TRACKED_CLIENTS];
int g_assists[MAX_TRACKED_CLIENTS];
int g_headshots[MAX_TRACKED_CLIENTS];
int g_damage[MAX_TRACKED_CLIENTS];
int g_healing[MAX_TRACKED_CLIENTS];
int g_captures[MAX_TRACKED_CLIENTS];
int g_defenses[MAX_TRACKED_CLIENTS];
int g_destructions[MAX_TRACKED_CLIENTS];
int g_dominations[MAX_TRACKED_CLIENTS];
int g_revenges[MAX_TRACKED_CLIENTS];
int g_invulns[MAX_TRACKED_CLIENTS];
int g_teleports[MAX_TRACKED_CLIENTS];
int g_backstabs[MAX_TRACKED_CLIENTS];
int g_bonus[MAX_TRACKED_CLIENTS];
int g_sentryKills[MAX_TRACKED_CLIENTS];
int g_sentryBuilds[MAX_TRACKED_CLIENTS];
int g_sentryDestroyed[MAX_TRACKED_CLIENTS];
int g_dispenserBuilds[MAX_TRACKED_CLIENTS];
int g_teleporterBuilds[MAX_TRACKED_CLIENTS];

int g_shotsFired[MAX_TRACKED_CLIENTS];
int g_shotsHit[MAX_TRACKED_CLIENTS];
int g_lastShotTick[MAX_TRACKED_CLIENTS];
int g_lastButtons[MAX_TRACKED_CLIENTS];
int g_nextAttackCountTick[MAX_TRACKED_CLIENTS];

int g_lastActiveTeam[MAX_TRACKED_CLIENTS];
bool g_seenClass[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_activeClass[MAX_TRACKED_CLIENTS];

int g_classKills[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDeaths[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classAssists[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classHeadshots[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDamage[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classHealing[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classCaptures[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDefenses[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDestructions[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDominations[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classRevenges[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classInvulns[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classTeleports[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classBackstabs[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classSentryKills[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classSentryBuilds[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classDispenserBuilds[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classTeleporterBuilds[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classShotsFired[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int g_classShotsHit[MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];

char r_map[MAX_SESSION_ROUNDS][64];
char r_winner[MAX_SESSION_ROUNDS][32];
int r_roundNumber[MAX_SESSION_ROUNDS];
int r_duration[MAX_SESSION_ROUNDS];
int r_redScore[MAX_SESSION_ROUNDS];
int r_bluScore[MAX_SESSION_ROUNDS];
int r_playerCount[MAX_SESSION_ROUNDS];

char r_name[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][96];
char r_steam[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][64];
char r_team[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][16];
char r_class[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][32];

int r_kills[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_deaths[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_assists[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_headshots[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_accuracy[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_shotsFired[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_shotsHit[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_damage[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_healing[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_captures[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_defenses[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_destructions[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_dominations[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_revenges[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_invulns[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_teleports[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_backstabs[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_bonus[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_sentryKills[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_sentryBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_sentryDestroyed[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_dispenserBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];
int r_teleporterBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS];

bool r_seenClass[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];

int r_classKills[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDeaths[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classAssists[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classHeadshots[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDamage[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classHealing[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classCaptures[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDefenses[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDestructions[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDominations[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classRevenges[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classInvulns[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classTeleports[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classBackstabs[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classSentryKills[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classSentryBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classDispenserBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classTeleporterBuilds[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classShotsFired[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];
int r_classShotsHit[MAX_SESSION_ROUNDS][MAX_TRACKED_CLIENTS][MAX_TF_CLASSES];

ConVar g_cvarAutoExport;
ConVar g_cvarSnapshotSeconds;
ConVar g_cvarExportBots;

public void OnPluginStart()
{
    g_cvarAutoExport = CreateConVar("sm_statforge_auto_export", "1", "Automatically create and update daily JSON while server/listen server is running.", FCVAR_NOTIFY, true, 0.0, true, 1.0);
    g_cvarSnapshotSeconds = CreateConVar("sm_statforge_snapshot_seconds", "20", "How often the live JSON is rewritten while data changes. 0 disables timer snapshots.", FCVAR_NOTIFY, true, 0.0, true, 300.0);
    g_cvarExportBots = CreateConVar("sm_statforge_export_bots", "1", "Include bots in exported JSON.", FCVAR_NOTIFY, true, 0.0, true, 1.0);

    RegAdminCmd("sm_statforge_export", Cmd_ManualExport, ADMFLAG_GENERIC, "Force-write the current StatForge JSON now.");
    RegAdminCmd("sm_statforge_status", Cmd_Status, ADMFLAG_GENERIC, "Show StatForge tracking/export status.");
    RegAdminCmd("sm_statforge_reset", Cmd_Reset, ADMFLAG_GENERIC, "Reset current StatForge session counters.");

    HookEvent("teamplay_round_start", Event_RoundStart, EventHookMode_PostNoCopy);
    HookEvent("teamplay_setup_finished", Event_RoundStartSoft, EventHookMode_PostNoCopy);
    HookEvent("teamplay_round_win", Event_RoundEnd, EventHookMode_Post);
    HookEvent("teamplay_round_stalemate", Event_RoundEnd, EventHookMode_Post);
    HookEvent("teamplay_win_panel", Event_RoundEnd, EventHookMode_Post);
    HookEvent("teamplay_game_over", Event_RoundEnd, EventHookMode_Post);

    HookEvent("player_death", Event_PlayerDeath, EventHookMode_Post);
    HookEvent("player_team", Event_PlayerTeam, EventHookMode_Post);
    HookEvent("player_changeclass", Event_PlayerChangeClass, EventHookMode_Post);
    HookEvent("player_spawn", Event_PlayerSpawn, EventHookMode_Post);
    HookEvent("post_inventory_application", Event_PlayerSpawn, EventHookMode_Post);
    HookEvent("player_hurt", Event_PlayerHurt, EventHookMode_Post);
    HookEvent("player_healed", Event_PlayerHealed, EventHookMode_Post);

    HookEvent("teamplay_point_captured", Event_PointCaptured, EventHookMode_Post);
    HookEvent("object_destroyed", Event_ObjectDestroyed, EventHookMode_Post);
    HookEventEx("object_built", Event_ObjectBuilt, EventHookMode_Post);
    HookEventEx("player_teleported", Event_PlayerTeleported, EventHookMode_Post);
    HookEventEx("player_invulned", Event_PlayerInvulned, EventHookMode_Post);
    HookEventEx("teamplay_capture_blocked", Event_CaptureBlocked, EventHookMode_Post);

    AutoExecConfig(true, "tf2_statforge");
    CreateExportFolders();

    for (int client = 1; client <= MaxClients && client < MAX_TRACKED_CLIENTS; client++)
    {
        if (IsClientInGame(client))
        {
            SDKHook(client, SDKHook_FireBulletsPost, OnFireBulletsPost);
        }
    }
}

public void OnMapStart()
{
    GetCurrentMap(g_currentMap, sizeof(g_currentMap));

    if (g_cvarAutoExport.BoolValue)
    {
        if (g_sessionActive)
        {
            SaveCurrentRoundIfNeeded();
            WriteLiveJson("map_change_finalize");
            CloseSessionState();
        }

        StartSessionIfNeeded();
        StartNewRound();
        WriteLiveJson("map_start");
        StartSnapshotTimer();
    }
}

public void OnMapEnd()
{
    if (g_sessionActive)
    {
        SaveCurrentRoundIfNeeded();
        WriteLiveJson("map_end");
        CloseSessionState();
    }

    StopSnapshotTimer();
}

public void OnPluginEnd()
{
    if (g_sessionActive)
    {
        SaveCurrentRoundIfNeeded();
        WriteLiveJson("plugin_end");
        CloseSessionState();
    }

    StopSnapshotTimer();
}

public void OnClientPutInServer(int client)
{
    if (client > 0 && client <= MaxClients)
    {
        SDKHook(client, SDKHook_FireBulletsPost, OnFireBulletsPost);
    }

    if (!IsValidTrackedClient(client)) return;

    StartSessionIfNeeded();

    if (!g_roundActive)
    {
        StartNewRound();
    }

    g_dirty = true;
}

public void OnClientDisconnect(int client)
{
    if (client > 0 && client <= MaxClients)
    {
        SDKUnhook(client, SDKHook_FireBulletsPost, OnFireBulletsPost);
    }
}

public Action Cmd_ManualExport(int client, int args)
{
    StartSessionIfNeeded();

    if (!g_roundActive && g_roundNumber <= 0)
    {
        StartNewRound();
    }

    WriteLiveJson("manual_export");
    ReplyToCommand(client, "[StatForge] JSON written: addons/sourcemod/data/%s", g_liveFile);

    return Plugin_Handled;
}

public Action Cmd_Status(int client, int args)
{
    ReplyToCommand(client, "[StatForge] version 0.23.0 | session=%s | current_round=%d | saved_rounds=%d | live_slot=%d | dirty=%d", g_sessionId, g_roundNumber, g_savedRounds, g_currentLiveSlot, g_dirty ? 1 : 0);
    ReplyToCommand(client, "[StatForge] live file: addons/sourcemod/data/%s", g_liveFile);

    return Plugin_Handled;
}

public Action Cmd_Reset(int client, int args)
{
    ResetAllStats();
    ClearSavedRounds();

    g_roundNumber = 0;
    g_sessionActive = false;
    g_roundActive = false;
    g_roundSaved = false;

    StartSessionIfNeeded();
    StartNewRound();
    WriteLiveJson("reset");

    ReplyToCommand(client, "[StatForge] session reset and new JSON created.");

    return Plugin_Handled;
}

public void Event_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
    StartSessionIfNeeded();

    if (g_roundActive && !g_roundSaved)
    {
        if (HasAnyCurrentRoundStats())
        {
            SaveCurrentRoundIfNeeded();
            StartNewRound();
        }
        else
        {
            g_matchStartUnix = GetTime();
            g_roundSaved = false;
            g_dirty = true;
        }
    }
    else
    {
        StartNewRound();
    }

    WriteLiveJson("round_start");
}

public void Event_RoundStartSoft(Event event, const char[] name, bool dontBroadcast)
{
    StartSessionIfNeeded();

    if (!g_roundActive)
    {
        StartNewRound();
    }

    g_dirty = true;
}

public void Event_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
    StartSessionIfNeeded();
    SetWinnerFromEvent(event);
    SaveCurrentRoundIfNeeded();
    WriteLiveJson(name);
}

public void Event_PlayerTeam(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int client = GetClientOfUserId(event.GetInt("userid"));
    if (!IsValidTrackedClient(client)) return;

    int team = event.GetInt("team");

    if (team == 2 || team == 3)
    {
        g_lastActiveTeam[client] = team;
    }

    MarkCurrentClassSeen(client);
    g_dirty = true;
}

public void Event_PlayerChangeClass(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int client = GetClientOfUserId(event.GetInt("userid"));
    if (!IsValidTrackedClient(client)) return;

    int cls = event.GetInt("class");

    if (cls > 0 && cls < MAX_TF_CLASSES)
    {
        g_activeClass[client] = cls;
        g_seenClass[client][cls] = true;
    }
    else
    {
        UpdateActiveClass(client);
    }

    int team = GetClientTeam(client);

    if (team == 2 || team == 3)
    {
        g_lastActiveTeam[client] = team;
    }

    g_dirty = true;
}

public void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int client = GetClientOfUserId(event.GetInt("userid"));
    if (!IsValidTrackedClient(client)) return;

    UpdateActiveClass(client);
    MarkCurrentClassSeen(client);

    int team = GetClientTeam(client);

    if (team == 2 || team == 3)
    {
        g_lastActiveTeam[client] = team;
    }

    g_dirty = true;
}

public void Event_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int victim = GetClientOfUserId(event.GetInt("userid"));
    int attacker = GetClientOfUserId(event.GetInt("attacker"));
    int assister = GetClientOfUserId(event.GetInt("assister"));

    char weapon[64];
    event.GetString("weapon", weapon, sizeof(weapon));

    UpdateActiveClass(victim);
    UpdateActiveClass(attacker);
    UpdateActiveClass(assister);

    RememberActiveTeam(victim);
    RememberActiveTeam(attacker);
    RememberActiveTeam(assister);

    int victimClass = GetTrackedClassIndex(victim);
    int attackerClass = GetEventClassIndex(attacker, weapon);
    int assisterClass = GetTrackedClassIndex(assister);

    if (IsValidTrackedClient(victim))
    {
        AddClassSeen(victim, victimClass);
        g_deaths[victim]++;

        if (victimClass > 0)
        {
            g_classDeaths[victim][victimClass]++;
        }

        g_dirty = true;
    }

    if (IsValidTrackedClient(attacker) && attacker != victim)
    {
        AddClassSeen(attacker, attackerClass);
        g_kills[attacker]++;

        if (attackerClass > 0)
        {
            g_classKills[attacker][attackerClass]++;
        }

        g_dirty = true;
    }

    if (IsValidTrackedClient(assister) && assister != attacker && assister != victim)
    {
        AddClassSeen(assister, assisterClass);
        g_assists[assister]++;

        if (assisterClass > 0)
        {
            g_classAssists[assister][assisterClass]++;
        }

        g_dirty = true;
    }

    int customKill = event.GetInt("customkill");
    bool headshot = event.GetBool("headshot");

    if (customKill == 1)
    {
        headshot = true;
    }

    if (StrContains(weapon, "headshot", false) >= 0)
    {
        headshot = true;
    }

    if (headshot && IsValidTrackedClient(attacker) && attacker != victim)
    {
        g_headshots[attacker]++;

        if (attackerClass > 0)
        {
            g_classHeadshots[attacker][attackerClass]++;
        }

        g_dirty = true;
    }

    if (IsValidTrackedClient(attacker) && attacker != victim)
    {
        if (event.GetInt("dominated") > 0)
        {
            g_dominations[attacker]++;

            if (attackerClass > 0)
            {
                g_classDominations[attacker][attackerClass]++;
            }
        }

        if (event.GetInt("revenge") > 0)
        {
            g_revenges[attacker]++;

            if (attackerClass > 0)
            {
                g_classRevenges[attacker][attackerClass]++;
            }
        }

        if (customKill == 2 || StrContains(weapon, "knife", false) >= 0)
        {
            g_backstabs[attacker]++;

            if (attackerClass > 0)
            {
                g_classBackstabs[attacker][attackerClass]++;
            }
        }

        if (StrContains(weapon, "sentry", false) >= 0 || StrContains(weapon, "obj_sentrygun", false) >= 0)
        {
            g_sentryKills[attacker]++;

            if (attackerClass > 0)
            {
                g_classSentryKills[attacker][attackerClass]++;
            }
        }
    }
}

public void Event_PlayerHurt(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int attacker = GetClientOfUserId(event.GetInt("attacker"));
    int victim = GetClientOfUserId(event.GetInt("userid"));
    int damage = event.GetInt("damageamount");

    if (!IsValidTrackedClient(attacker)) return;
    if (attacker == victim) return;
    if (damage <= 0) return;

    UpdateActiveClass(attacker);
    RememberActiveTeam(attacker);

    int cls = GetTrackedClassIndex(attacker);
    AddClassSeen(attacker, cls);

    g_damage[attacker] += damage;

    if (cls > 0)
    {
        g_classDamage[attacker][cls] += damage;
    }

    AddShotHit(attacker);

    g_dirty = true;
}

public void Event_PlayerHealed(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int healer = GetClientOfUserId(event.GetInt("healer"));
    int amount = event.GetInt("amount");

    if (IsValidTrackedClient(healer) && amount > 0)
    {
        MarkCurrentClassSeen(healer);
        RememberActiveTeam(healer);

        g_healing[healer] += amount;

        int cls = GetTrackedClassIndex(healer);
        AddClassSeen(healer, cls);

        if (cls > 0)
        {
            g_classHealing[healer][cls] += amount;
        }

        g_dirty = true;
    }
}

public void Event_PointCaptured(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    char cappers[128];
    event.GetString("cappers", cappers, sizeof(cappers));

    int len = strlen(cappers);

    for (int i = 0; i < len; i++)
    {
        int client = cappers[i];

        if (IsValidTrackedClient(client))
        {
            MarkCurrentClassSeen(client);
            RememberActiveTeam(client);

            g_captures[client]++;

            int cls = GetTrackedClassIndex(client);
            AddClassSeen(client, cls);

            if (cls > 0)
            {
                g_classCaptures[client][cls]++;
            }

            g_dirty = true;
        }
    }
}

public void Event_ObjectDestroyed(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int attacker = GetClientOfUserId(event.GetInt("attacker"));
    int owner = GetClientOfUserId(event.GetInt("userid"));

    if (IsValidTrackedClient(attacker))
    {
        MarkCurrentClassSeen(attacker);
        RememberActiveTeam(attacker);

        g_defenses[attacker]++;
        g_destructions[attacker]++;

        int cls = GetTrackedClassIndex(attacker);
        AddClassSeen(attacker, cls);

        if (cls > 0)
        {
            g_classDefenses[attacker][cls]++;
            g_classDestructions[attacker][cls]++;
        }

        g_dirty = true;
    }

    if (IsValidTrackedClient(owner))
    {
        g_sentryDestroyed[owner]++;
        g_dirty = true;
    }
}

public void Event_ObjectBuilt(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int builder = GetClientOfUserId(event.GetInt("userid"));
    if (!IsValidTrackedClient(builder)) return;

    MarkCurrentClassSeen(builder);
    RememberActiveTeam(builder);

    int objectType = event.GetInt("object");
    int cls = GetTrackedClassIndex(builder);

    AddClassSeen(builder, cls);

    if (objectType == 2)
    {
        g_sentryBuilds[builder]++;

        if (cls > 0)
        {
            g_classSentryBuilds[builder][cls]++;
        }
    }
    else if (objectType == 0)
    {
        g_dispenserBuilds[builder]++;

        if (cls > 0)
        {
            g_classDispenserBuilds[builder][cls]++;
        }
    }
    else if (objectType == 1)
    {
        g_teleporterBuilds[builder]++;

        if (cls > 0)
        {
            g_classTeleporterBuilds[builder][cls]++;
        }
    }

    g_dirty = true;
}

public void Event_PlayerTeleported(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int builder = GetClientOfUserId(event.GetInt("builderid"));

    if (!IsValidTrackedClient(builder))
    {
        builder = GetClientOfUserId(event.GetInt("userid"));
    }

    if (!IsValidTrackedClient(builder)) return;

    MarkCurrentClassSeen(builder);
    RememberActiveTeam(builder);

    g_teleports[builder]++;

    int cls = GetTrackedClassIndex(builder);
    AddClassSeen(builder, cls);

    if (cls > 0)
    {
        g_classTeleports[builder][cls]++;
    }

    g_dirty = true;
}

public void Event_PlayerInvulned(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int medic = GetClientOfUserId(event.GetInt("medic_userid"));

    if (!IsValidTrackedClient(medic))
    {
        medic = GetClientOfUserId(event.GetInt("userid"));
    }

    if (!IsValidTrackedClient(medic)) return;

    MarkCurrentClassSeen(medic);
    RememberActiveTeam(medic);

    g_invulns[medic]++;

    int cls = GetTrackedClassIndex(medic);
    AddClassSeen(medic, cls);

    if (cls > 0)
    {
        g_classInvulns[medic][cls]++;
    }

    g_dirty = true;
}

public void Event_CaptureBlocked(Event event, const char[] name, bool dontBroadcast)
{
    EnsureRoundActive();

    int blocker = GetClientOfUserId(event.GetInt("blocker"));

    if (!IsValidTrackedClient(blocker))
    {
        blocker = GetClientOfUserId(event.GetInt("userid"));
    }

    if (!IsValidTrackedClient(blocker)) return;

    MarkCurrentClassSeen(blocker);
    RememberActiveTeam(blocker);

    g_defenses[blocker]++;

    int cls = GetTrackedClassIndex(blocker);
    AddClassSeen(blocker, cls);

    if (cls > 0)
    {
        g_classDefenses[blocker][cls]++;
    }

    g_dirty = true;
}

public void OnFireBulletsPost(int client, int shots, const char[] weaponname)
{
    if (!IsValidTrackedClient(client)) return;

    AddShotFired(client, 1);
}

public Action OnPlayerRunCmd(
    int client,
    int &buttons,
    int &impulse,
    float vel[3],
    float angles[3],
    int &weapon,
    int &subtype,
    int &cmdnum,
    int &tickcount,
    int &seed,
    int mouse[2]
)
{
    if (!IsValidTrackedClient(client))
    {
        return Plugin_Continue;
    }

    bool attackingNow = (buttons & IN_ATTACK) != 0;
    bool attackingBefore = (g_lastButtons[client] & IN_ATTACK) != 0;

    if (attackingNow && !attackingBefore)
    {
        int tick = GetGameTickCount();

        if (tick >= g_nextAttackCountTick[client])
        {
            if (ShouldCountAttackAsShot(client))
            {
                AddShotFired(client, 1);
                g_nextAttackCountTick[client] = tick + 2;
            }
        }
    }

    g_lastButtons[client] = buttons;

    return Plugin_Continue;
}

bool ShouldCountAttackAsShot(int client)
{
    if (!IsValidTrackedClient(client)) return false;
    if (!IsPlayerAlive(client)) return false;

    int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");

    if (weapon <= MaxClients || !IsValidEntity(weapon))
    {
        return false;
    }

    char classname[64];
    GetEntityClassname(weapon, classname, sizeof(classname));

    if (StrContains(classname, "tf_weapon_", false) >= 0)
    {
        return true;
    }

    return false;
}

void AddShotFired(int client, int amount)
{
    if (!IsValidTrackedClient(client)) return;

    if (amount <= 0)
    {
        amount = 1;
    }

    int tick = GetGameTickCount();

    if (g_lastShotTick[client] == tick)
    {
        return;
    }

    g_lastShotTick[client] = tick;

    UpdateActiveClass(client);
    RememberActiveTeam(client);

    int cls = GetTrackedClassIndex(client);
    AddClassSeen(client, cls);

    g_shotsFired[client] += amount;

    if (cls > 0 && cls < MAX_TF_CLASSES)
    {
        g_classShotsFired[client][cls] += amount;
    }

    g_dirty = true;
}

void AddShotHit(int client)
{
    if (!IsValidTrackedClient(client)) return;

    UpdateActiveClass(client);

    int cls = GetTrackedClassIndex(client);
    AddClassSeen(client, cls);

    g_shotsHit[client]++;

    if (cls > 0 && cls < MAX_TF_CLASSES)
    {
        g_classShotsHit[client][cls]++;
    }

    g_dirty = true;
}

int CalculateAccuracyForClient(int client)
{
    if (client <= 0 || client >= MAX_TRACKED_CLIENTS) return 0;
    return CalculateAccuracyFromCounts(g_shotsFired[client], g_shotsHit[client]);
}

int CalculateAccuracyFromCounts(int shotsFired, int shotsHit)
{
    if (shotsFired <= 0) return 0;

    int accuracy = RoundToNearest(float(shotsHit) / float(shotsFired) * 100.0);

    if (accuracy < 0)
    {
        accuracy = 0;
    }

    if (accuracy > 100)
    {
        accuracy = 100;
    }

    return accuracy;
}

public Action Timer_Snapshot(Handle timer)
{
    g_snapshotTimer = null;

    if (g_sessionActive && g_cvarAutoExport.BoolValue && g_dirty)
    {
        WriteLiveJson("snapshot");
    }

    StartSnapshotTimer();

    return Plugin_Stop;
}

void StartSnapshotTimer()
{
    StopSnapshotTimer();

    int seconds = g_cvarSnapshotSeconds.IntValue;

    if (seconds > 0)
    {
        g_snapshotTimer = CreateTimer(float(seconds), Timer_Snapshot, _, TIMER_FLAG_NO_MAPCHANGE);
    }
}

void StopSnapshotTimer()
{
    if (g_snapshotTimer != null)
    {
        KillTimer(g_snapshotTimer);
        g_snapshotTimer = null;
    }
}

void CloseSessionState()
{
    g_sessionActive = false;
    g_roundActive = false;
    g_roundSaved = false;
    g_dirty = false;
    g_roundNumber = 0;
    g_savedRounds = 0;

    ResetAllStats();

    g_currentLiveSlot = -1;
}

void StartSessionIfNeeded()
{
    if (g_sessionActive) return;

    CreateExportFolders();

    g_sessionStartUnix = GetTime();

    FormatTime(g_sessionId, sizeof(g_sessionId), "tf2_session_%Y%m%d_%H%M%S", g_sessionStartUnix);
    Format(g_liveFile, sizeof(g_liveFile), "%s/%s_live.json", EXPORT_DAILY, g_sessionId);

    GetCurrentMap(g_currentMap, sizeof(g_currentMap));

    ClearSavedRounds();
    ResetAllStats();

    g_roundNumber = 0;
    g_roundActive = false;
    g_roundSaved = false;
    g_currentLiveSlot = -1;

    strcopy(g_currentWinner, sizeof(g_currentWinner), "Unknown");

    g_sessionActive = true;
    g_dirty = true;
}

void EnsureRoundActive()
{
    StartSessionIfNeeded();

    if (!g_roundActive)
    {
        StartNewRound();
    }
}

void StartNewRound()
{
    g_roundNumber++;

    if (g_roundNumber <= 0)
    {
        g_roundNumber = 1;
    }

    GetCurrentMap(g_currentMap, sizeof(g_currentMap));

    g_matchStartUnix = GetTime();
    g_roundActive = true;
    g_roundSaved = false;

    strcopy(g_currentWinner, sizeof(g_currentWinner), "Unknown");

    g_currentLiveSlot = -1;

    ResetAllStats();

    g_dirty = true;
}

void SetWinnerFromEvent(Event event)
{
    int team = event.GetInt("team");

    if (team != 2 && team != 3)
    {
        team = event.GetInt("winning_team");
    }

    if (team != 2 && team != 3)
    {
        team = event.GetInt("winner");
    }

    if (team != 2 && team != 3)
    {
        team = event.GetInt("teamid");
    }

    if (team == 2)
    {
        strcopy(g_currentWinner, sizeof(g_currentWinner), "RED");
    }
    else if (team == 3)
    {
        strcopy(g_currentWinner, sizeof(g_currentWinner), "BLU");
    }
    else
    {
        InferWinnerFromScores(g_currentWinner, sizeof(g_currentWinner));
    }
}

bool HasAnyCurrentRoundStats()
{
    for (int client = 1; client < MAX_TRACKED_CLIENTS; client++)
    {
        if (
            g_kills[client] ||
            g_deaths[client] ||
            g_assists[client] ||
            g_damage[client] ||
            g_healing[client] ||
            g_captures[client] ||
            g_defenses[client] ||
            g_shotsFired[client] ||
            g_shotsHit[client] ||
            g_headshots[client]
        )
        {
            return true;
        }
    }

    return false;
}

void SaveCurrentRoundIfNeeded()
{
    if (!g_sessionActive || g_roundSaved || g_roundNumber <= 0) return;

    SnapshotCurrentRound(true);

    g_roundSaved = true;
    g_roundActive = false;
    g_dirty = true;
}

void BuildStatForgePlayerId(int client, char[] buffer, int maxlen)
{
    if (IsFakeClient(client))
    {
        char botName[96];
        char cleanName[96];

        GetClientName(client, botName, sizeof(botName));
        SanitizeId(botName, cleanName, sizeof(cleanName));

        Format(buffer, maxlen, "BOT_%d_%s", GetClientUserId(client), cleanName);
        return;
    }

    if (!GetClientAuthId(client, AuthId_Steam2, buffer, maxlen, true))
    {
        Format(buffer, maxlen, "UNKNOWN_%d", GetClientUserId(client));
    }
}

void SanitizeId(const char[] input, char[] output, int maxlen)
{
    int out = 0;

    for (int i = 0; input[i] != '\0' && out < maxlen - 1; i++)
    {
        char ch = input[i];

        if (
            (ch >= 'A' && ch <= 'Z') ||
            (ch >= 'a' && ch <= 'z') ||
            (ch >= '0' && ch <= '9')
        )
        {
            output[out++] = ch;
        }
        else
        {
            output[out++] = '_';
        }
    }

    output[out] = '\0';

    if (out == 0)
    {
        strcopy(output, maxlen, "bot");
    }
}

void SnapshotCurrentRound(bool finalSnapshot)
{
    if (!g_sessionActive || g_roundNumber <= 0) return;

    int r = g_currentLiveSlot;

    if (r < 0)
    {
        if (g_savedRounds >= MAX_SESSION_ROUNDS)
        {
            LogError("[StatForge] Max saved rounds reached. Increase MAX_SESSION_ROUNDS if needed.");
            return;
        }

        r = g_savedRounds;
        g_savedRounds++;
        g_currentLiveSlot = r;
    }

    int oldPlayerCount = r_playerCount[r];

    r_roundNumber[r] = g_roundNumber;
    strcopy(r_map[r], sizeof(r_map[]), g_currentMap);

    int duration = GetTime() - g_matchStartUnix;

    if (duration < 0)
    {
        duration = 0;
    }

    r_duration[r] = duration;
    r_redScore[r] = GetTeamScore(2);
    r_bluScore[r] = GetTeamScore(3);

    if (StrEqual(g_currentWinner, "Unknown", false))
    {
        InferWinnerFromScores(g_currentWinner, sizeof(g_currentWinner));
    }

    strcopy(r_winner[r], sizeof(r_winner[]), g_currentWinner);

    int newCount = 0;

    for (int client = 1; client <= MaxClients && client < MAX_TRACKED_CLIENTS; client++)
    {
        if (!IsValidTrackedClient(client)) continue;

        int slot = newCount;

        if (slot >= MAX_TRACKED_CLIENTS)
        {
            break;
        }

        newCount++;

        char name[96];
        char steamId[64];
        char safeName[192];

        GetClientName(client, name, sizeof(name));
        EscapeJson(name, safeName, sizeof(safeName));
        strcopy(r_name[r][slot], sizeof(r_name[][]), safeName);

        BuildStatForgePlayerId(client, steamId, sizeof(steamId));
        strcopy(r_steam[r][slot], sizeof(r_steam[][]), steamId);

        RememberActiveTeam(client);
        UpdateActiveClass(client);

        int team = GetClientTeam(client);

        if (team != 2 && team != 3 && (g_lastActiveTeam[client] == 2 || g_lastActiveTeam[client] == 3))
        {
            team = g_lastActiveTeam[client];
        }

        if (team == 2)
        {
            strcopy(r_team[r][slot], sizeof(r_team[][]), "RED");
        }
        else if (team == 3)
        {
            strcopy(r_team[r][slot], sizeof(r_team[][]), "BLU");
        }
        else
        {
            strcopy(r_team[r][slot], sizeof(r_team[][]), "Spectator");
        }

        char clsName[32];
        GetPrimaryClassName(client, clsName, sizeof(clsName));
        strcopy(r_class[r][slot], sizeof(r_class[][]), clsName);

        r_kills[r][slot] = g_kills[client];
        r_deaths[r][slot] = g_deaths[client];
        r_assists[r][slot] = g_assists[client];
        r_headshots[r][slot] = g_headshots[client];

        r_shotsFired[r][slot] = g_shotsFired[client];
        r_shotsHit[r][slot] = g_shotsHit[client];
        r_accuracy[r][slot] = CalculateAccuracyForClient(client);

        r_damage[r][slot] = g_damage[client];
        r_healing[r][slot] = g_healing[client];
        r_captures[r][slot] = g_captures[client];
        r_defenses[r][slot] = g_defenses[client];
        r_destructions[r][slot] = g_destructions[client];
        r_dominations[r][slot] = g_dominations[client];
        r_revenges[r][slot] = g_revenges[client];
        r_invulns[r][slot] = g_invulns[client];
        r_teleports[r][slot] = g_teleports[client];
        r_backstabs[r][slot] = g_backstabs[client];
        r_bonus[r][slot] = g_bonus[client];
        r_sentryKills[r][slot] = g_sentryKills[client];
        r_sentryBuilds[r][slot] = g_sentryBuilds[client];
        r_sentryDestroyed[r][slot] = g_sentryDestroyed[client];
        r_dispenserBuilds[r][slot] = g_dispenserBuilds[client];
        r_teleporterBuilds[r][slot] = g_teleporterBuilds[client];

        for (int c = 0; c < MAX_TF_CLASSES; c++)
        {
            r_classKills[r][slot][c] = g_classKills[client][c];
            r_classDeaths[r][slot][c] = g_classDeaths[client][c];
            r_classAssists[r][slot][c] = g_classAssists[client][c];
            r_classHeadshots[r][slot][c] = g_classHeadshots[client][c];
            r_classDamage[r][slot][c] = g_classDamage[client][c];
            r_classHealing[r][slot][c] = g_classHealing[client][c];
            r_classCaptures[r][slot][c] = g_classCaptures[client][c];
            r_classDefenses[r][slot][c] = g_classDefenses[client][c];
            r_classDestructions[r][slot][c] = g_classDestructions[client][c];
            r_classDominations[r][slot][c] = g_classDominations[client][c];
            r_classRevenges[r][slot][c] = g_classRevenges[client][c];
            r_classInvulns[r][slot][c] = g_classInvulns[client][c];
            r_classTeleports[r][slot][c] = g_classTeleports[client][c];
            r_classBackstabs[r][slot][c] = g_classBackstabs[client][c];
            r_classSentryKills[r][slot][c] = g_classSentryKills[client][c];
            r_classSentryBuilds[r][slot][c] = g_classSentryBuilds[client][c];
            r_classDispenserBuilds[r][slot][c] = g_classDispenserBuilds[client][c];
            r_classTeleporterBuilds[r][slot][c] = g_classTeleporterBuilds[client][c];
            r_classShotsFired[r][slot][c] = g_classShotsFired[client][c];
            r_classShotsHit[r][slot][c] = g_classShotsHit[client][c];
            r_seenClass[r][slot][c] = g_seenClass[client][c];
        }
    }

    if (newCount > 0 || oldPlayerCount == 0)
    {
        r_playerCount[r] = newCount;
    }

    if (finalSnapshot)
    {
        g_currentLiveSlot = -1;
    }
}

void ClearSavedRounds()
{
    g_savedRounds = 0;
    g_currentLiveSlot = -1;

    for (int r = 0; r < MAX_SESSION_ROUNDS; r++)
    {
        r_playerCount[r] = 0;
    }
}

void CreateExportFolders()
{
    CreateDirectorySafe(EXPORT_ROOT);
    CreateDirectorySafe(EXPORT_DAILY);
}

void CreateDirectorySafe(const char[] path)
{
    char full[PLATFORM_MAX_PATH];

    BuildPath(Path_SM, full, sizeof(full), "data/%s", path);

    if (!DirExists(full))
    {
        CreateDirectory(full, 511);
    }
}

bool IsValidTrackedClient(int client)
{
    if (client <= 0) return false;
    if (client > MaxClients) return false;
    if (client >= MAX_TRACKED_CLIENTS) return false;
    if (!IsClientInGame(client)) return false;
    if (IsFakeClient(client) && !g_cvarExportBots.BoolValue) return false;

    return true;
}

void ResetAllStats()
{
    for (int i = 1; i < MAX_TRACKED_CLIENTS; i++)
    {
        g_kills[i] = 0;
        g_deaths[i] = 0;
        g_assists[i] = 0;
        g_headshots[i] = 0;
        g_damage[i] = 0;
        g_healing[i] = 0;
        g_captures[i] = 0;
        g_defenses[i] = 0;
        g_destructions[i] = 0;
        g_dominations[i] = 0;
        g_revenges[i] = 0;
        g_invulns[i] = 0;
        g_teleports[i] = 0;
        g_backstabs[i] = 0;
        g_bonus[i] = 0;
        g_sentryKills[i] = 0;
        g_sentryBuilds[i] = 0;
        g_sentryDestroyed[i] = 0;
        g_dispenserBuilds[i] = 0;
        g_teleporterBuilds[i] = 0;

        g_shotsFired[i] = 0;
        g_shotsHit[i] = 0;
        g_lastShotTick[i] = 0;
        g_lastButtons[i] = 0;
        g_nextAttackCountTick[i] = 0;

        g_lastActiveTeam[i] = 0;
        g_activeClass[i] = 0;

        for (int c = 0; c < MAX_TF_CLASSES; c++)
        {
            g_seenClass[i][c] = false;

            g_classKills[i][c] = 0;
            g_classDeaths[i][c] = 0;
            g_classAssists[i][c] = 0;
            g_classHeadshots[i][c] = 0;
            g_classDamage[i][c] = 0;
            g_classHealing[i][c] = 0;
            g_classCaptures[i][c] = 0;
            g_classDefenses[i][c] = 0;
            g_classDestructions[i][c] = 0;
            g_classDominations[i][c] = 0;
            g_classRevenges[i][c] = 0;
            g_classInvulns[i][c] = 0;
            g_classTeleports[i][c] = 0;
            g_classBackstabs[i][c] = 0;
            g_classSentryKills[i][c] = 0;
            g_classSentryBuilds[i][c] = 0;
            g_classDispenserBuilds[i][c] = 0;
            g_classTeleporterBuilds[i][c] = 0;

            g_classShotsFired[i][c] = 0;
            g_classShotsHit[i][c] = 0;
        }
    }
}

void WriteLiveJson(const char[] reason)
{
    if (!g_sessionActive) return;

    char finalPath[PLATFORM_MAX_PATH];
    char tmpPath[PLATFORM_MAX_PATH];

    BuildPath(Path_SM, finalPath, sizeof(finalPath), "data/%s", g_liveFile);
    Format(tmpPath, sizeof(tmpPath), "%s.tmp", finalPath);

    if (FileExists(tmpPath))
    {
        DeleteFile(tmpPath);
    }

    File f = OpenFile(tmpPath, "w");

    if (f == null)
    {
        LogError("[StatForge] Could not open temp JSON file for writing: %s", tmpPath);
        return;
    }

    if (g_roundActive && !g_roundSaved)
    {
        SnapshotCurrentRound(false);
    }

    char exportedAt[64];
    FormatTime(exportedAt, sizeof(exportedAt), "%Y-%m-%dT%H:%M:%S", GetTime());

    f.WriteLine("{");
    f.WriteLine("  \"exported_at\": \"%s\",", exportedAt);
    f.WriteLine("  \"session_id\": \"%s\",", g_sessionId);
    f.WriteLine("  \"export_reason\": \"%s\",", reason);
    f.WriteLine("  \"day\": 1,");
    f.WriteLine("  \"matches\": [");

    bool firstMatch = true;

    for (int r = 0; r < g_savedRounds; r++)
    {
        if (!firstMatch)
        {
            f.WriteLine(",");
        }

        firstMatch = false;
        WriteSavedRound(f, r);
    }

    f.WriteLine("");
    f.WriteLine("  ]");
    f.WriteLine("}");

    FlushFile(f);
    delete f;

    if (FileExists(finalPath))
    {
        DeleteFile(finalPath);
    }

    bool published = false;

    if (FileExists(tmpPath))
    {
        published = RenameFile(finalPath, tmpPath);
    }

    if (!published && FileExists(tmpPath))
    {
        published = RenameFile(tmpPath, finalPath);
    }

    if (!published || !FileExists(finalPath))
    {
        LogError("[StatForge] Could not publish JSON. Temp remains: %s | Target: %s", tmpPath, finalPath);
        return;
    }

    g_dirty = false;

    PrintToServer("[StatForge] Valid JSON published: addons/sourcemod/data/%s", g_liveFile);
}

void WriteSavedRound(File f, int r)
{
    f.WriteLine("    {");
    f.WriteLine("      \"match\": {");
    f.WriteLine("        \"match_id\": \"%s_round_%02d\",", r_map[r], r_roundNumber[r]);
    f.WriteLine("        \"label\": \"Round %d\",", r_roundNumber[r]);
    f.WriteLine("        \"map_name\": \"%s\",", r_map[r]);
    f.WriteLine("        \"duration_seconds\": %d,", r_duration[r]);
    f.WriteLine("        \"duration\": \"%02d:%02d\",", r_duration[r] / 60, r_duration[r] % 60);
    f.WriteLine("        \"winner\": \"%s\",", r_winner[r]);
    f.WriteLine("        \"scores\": { \"RED\": %d, \"BLU\": %d }", r_redScore[r], r_bluScore[r]);
    f.WriteLine("      },");
    f.WriteLine("      \"players\": [");

    for (int p = 0; p < r_playerCount[r]; p++)
    {
        if (p > 0)
        {
            f.WriteLine(",");
        }

        WriteSavedPlayer(f, r, p);
    }

    f.WriteLine("");
    f.WriteLine("      ]");
    f.WriteLine("    }");
}

void WriteSavedPlayer(File f, int r, int p)
{
    f.WriteLine("        {");
    f.WriteLine("          \"name\": \"%s\",", r_name[r][p]);
    f.WriteLine("          \"steam_id\": \"%s\",", r_steam[r][p]);
    f.WriteLine("          \"team\": \"%s\",", r_team[r][p]);
    f.WriteLine("          \"class\": \"%s\",", r_class[r][p]);

    f.WriteLine("          \"kills\": %d,", r_kills[r][p]);
    f.WriteLine("          \"deaths\": %d,", r_deaths[r][p]);
    f.WriteLine("          \"assists\": %d,", r_assists[r][p]);

    f.WriteLine("          \"headshots\": %d,", r_headshots[r][p]);
    f.WriteLine("          \"head_shots\": %d,", r_headshots[r][p]);
    f.WriteLine("          \"head_shot\": %d,", r_headshots[r][p]);
    f.WriteLine("          \"Head Shot\": %d,", r_headshots[r][p]);

    f.WriteLine("          \"shots_fired\": %d,", r_shotsFired[r][p]);
    f.WriteLine("          \"shots_hit\": %d,", r_shotsHit[r][p]);

    f.WriteLine("          \"accuracy\": %d,", r_accuracy[r][p]);
    f.WriteLine("          \"Accuracy\": %d,", r_accuracy[r][p]);
    f.WriteLine("          \"aim\": %d,", r_accuracy[r][p]);
    f.WriteLine("          \"AIM\": %d,", r_accuracy[r][p]);

    f.WriteLine("          \"damage\": %d,", r_damage[r][p]);
    f.WriteLine("          \"healing\": %d,", r_healing[r][p]);
    f.WriteLine("          \"captures\": %d,", r_captures[r][p]);
    f.WriteLine("          \"defenses\": %d,", r_defenses[r][p]);
    f.WriteLine("          \"destructions\": %d,", r_destructions[r][p]);
    f.WriteLine("          \"dominations\": %d,", r_dominations[r][p]);
    f.WriteLine("          \"revenges\": %d,", r_revenges[r][p]);
    f.WriteLine("          \"invulns\": %d,", r_invulns[r][p]);
    f.WriteLine("          \"teleports\": %d,", r_teleports[r][p]);
    f.WriteLine("          \"backstabs\": %d,", r_backstabs[r][p]);
    f.WriteLine("          \"bonus\": %d,", r_bonus[r][p]);
    f.WriteLine("          \"support\": %d,", r_healing[r][p] + (r_assists[r][p] * 100));
    f.WriteLine("          \"sentry_kills\": %d,", r_sentryKills[r][p]);
    f.WriteLine("          \"sentry_builds\": %d,", r_sentryBuilds[r][p]);
    f.WriteLine("          \"sentry_destroyed\": %d,", r_sentryDestroyed[r][p]);
    f.WriteLine("          \"dispenser_builds\": %d,", r_dispenserBuilds[r][p]);
    f.WriteLine("          \"teleporter_builds\": %d,", r_teleporterBuilds[r][p]);
    f.WriteLine("          \"teleporter_uses\": %d,", r_teleports[r][p]);

    WriteSavedClassBreakdown(f, r, p);

    f.WriteLine("          \"class_breakdown_done\": true");
    f.WriteLine("        }");
}

void WriteSavedClassBreakdown(File f, int r, int p)
{
    f.WriteLine("          \"class_breakdown\": [");

    bool firstClass = true;

    for (int c = 1; c < MAX_TF_CLASSES; c++)
    {
        int classAccuracy = CalculateAccuracyFromCounts(r_classShotsFired[r][p][c], r_classShotsHit[r][p][c]);

        int total =
            r_classKills[r][p][c] +
            r_classDeaths[r][p][c] +
            r_classAssists[r][p][c] +
            r_classHeadshots[r][p][c] +
            r_classDamage[r][p][c] +
            r_classHealing[r][p][c] +
            r_classCaptures[r][p][c] +
            r_classDefenses[r][p][c] +
            r_classSentryBuilds[r][p][c] +
            r_classTeleports[r][p][c] +
            r_classShotsFired[r][p][c] +
            r_classShotsHit[r][p][c];

        if (total <= 0 && !r_seenClass[r][p][c])
        {
            continue;
        }

        if (!firstClass)
        {
            f.WriteLine(",");
        }

        firstClass = false;

        char clsName[32];
        GetTFClassName(view_as<TFClassType>(c), clsName, sizeof(clsName));

        f.WriteLine("            {");
        f.WriteLine("              \"class\": \"%s\",", clsName);
        f.WriteLine("              \"kills\": %d,", r_classKills[r][p][c]);
        f.WriteLine("              \"deaths\": %d,", r_classDeaths[r][p][c]);
        f.WriteLine("              \"assists\": %d,", r_classAssists[r][p][c]);

        f.WriteLine("              \"headshots\": %d,", r_classHeadshots[r][p][c]);
        f.WriteLine("              \"head_shots\": %d,", r_classHeadshots[r][p][c]);
        f.WriteLine("              \"head_shot\": %d,", r_classHeadshots[r][p][c]);
        f.WriteLine("              \"Head Shot\": %d,", r_classHeadshots[r][p][c]);

        f.WriteLine("              \"shots_fired\": %d,", r_classShotsFired[r][p][c]);
        f.WriteLine("              \"shots_hit\": %d,", r_classShotsHit[r][p][c]);
        f.WriteLine("              \"accuracy\": %d,", classAccuracy);
        f.WriteLine("              \"Accuracy\": %d,", classAccuracy);
        f.WriteLine("              \"aim\": %d,", classAccuracy);
        f.WriteLine("              \"AIM\": %d,", classAccuracy);

        f.WriteLine("              \"damage\": %d,", r_classDamage[r][p][c]);
        f.WriteLine("              \"healing\": %d,", r_classHealing[r][p][c]);
        f.WriteLine("              \"captures\": %d,", r_classCaptures[r][p][c]);
        f.WriteLine("              \"defenses\": %d,", r_classDefenses[r][p][c]);
        f.WriteLine("              \"destructions\": %d,", r_classDestructions[r][p][c]);
        f.WriteLine("              \"dominations\": %d,", r_classDominations[r][p][c]);
        f.WriteLine("              \"revenges\": %d,", r_classRevenges[r][p][c]);
        f.WriteLine("              \"invulns\": %d,", r_classInvulns[r][p][c]);
        f.WriteLine("              \"teleports\": %d,", r_classTeleports[r][p][c]);
        f.WriteLine("              \"backstabs\": %d,", r_classBackstabs[r][p][c]);
        f.WriteLine("              \"sentry_kills\": %d,", r_classSentryKills[r][p][c]);
        f.WriteLine("              \"sentry_builds\": %d,", r_classSentryBuilds[r][p][c]);
        f.WriteLine("              \"dispenser_builds\": %d,", r_classDispenserBuilds[r][p][c]);
        f.WriteLine("              \"teleporter_builds\": %d,", r_classTeleporterBuilds[r][p][c]);
        f.WriteLine("              \"teleporter_uses\": %d", r_classTeleports[r][p][c]);
        f.WriteLine("            }");
    }

    f.WriteLine("");
    f.WriteLine("          ],");
}

int GetClassIndex(int client)
{
    if (!IsValidTrackedClient(client)) return 0;

    int cls = view_as<int>(TF2_GetPlayerClass(client));

    if (cls < 0 || cls >= MAX_TF_CLASSES)
    {
        return 0;
    }

    return cls;
}

int GetTrackedClassIndex(int client)
{
    if (!IsValidTrackedClient(client)) return 0;

    int current = GetClassIndex(client);

    if (current > 0 && current < MAX_TF_CLASSES)
    {
        g_activeClass[client] = current;
        return current;
    }

    if (g_activeClass[client] > 0 && g_activeClass[client] < MAX_TF_CLASSES)
    {
        return g_activeClass[client];
    }

    return 0;
}

void UpdateActiveClass(int client)
{
    if (!IsValidTrackedClient(client)) return;

    int cls = GetClassIndex(client);

    if (cls > 0 && cls < MAX_TF_CLASSES)
    {
        g_activeClass[client] = cls;
        g_seenClass[client][cls] = true;
    }
}

void AddClassSeen(int client, int cls)
{
    if (!IsValidTrackedClient(client)) return;

    if (cls > 0 && cls < MAX_TF_CLASSES)
    {
        g_seenClass[client][cls] = true;
        g_activeClass[client] = cls;
    }
}

int GetEventClassIndex(int client, const char[] weapon)
{
    if (!IsValidTrackedClient(client)) return 0;

    int weaponClass = InferClassFromWeapon(weapon);

    if (weaponClass > 0)
    {
        g_activeClass[client] = weaponClass;
        g_seenClass[client][weaponClass] = true;
        return weaponClass;
    }

    return GetTrackedClassIndex(client);
}

int InferClassFromWeapon(const char[] weapon)
{
    if (weapon[0] == '\0') return 0;

    if (StrContains(weapon, "flame", false) >= 0 || StrContains(weapon, "flare", false) >= 0 || StrContains(weapon, "axtinguisher", false) >= 0 || StrContains(weapon, "degreaser", false) >= 0 || StrContains(weapon, "backburner", false) >= 0 || StrContains(weapon, "phlog", false) >= 0 || StrContains(weapon, "dragons_fury", false) >= 0 || StrContains(weapon, "shotgun_pyro", false) >= 0)
        return view_as<int>(TFClass_Pyro);

    if (StrContains(weapon, "sniperrifle", false) >= 0 || StrContains(weapon, "huntsman", false) >= 0 || StrContains(weapon, "compound_bow", false) >= 0 || StrContains(weapon, "smg", false) >= 0 || StrContains(weapon, "jar", false) >= 0)
        return view_as<int>(TFClass_Sniper);

    if (StrContains(weapon, "rocket", false) >= 0 || StrContains(weapon, "blackbox", false) >= 0 || StrContains(weapon, "directhit", false) >= 0 || StrContains(weapon, "shotgun_soldier", false) >= 0 || StrContains(weapon, "market_gardener", false) >= 0)
        return view_as<int>(TFClass_Soldier);

    if (StrContains(weapon, "pipe", false) >= 0 || StrContains(weapon, "sticky", false) >= 0 || StrContains(weapon, "grenade", false) >= 0 || StrContains(weapon, "sword", false) >= 0 || StrContains(weapon, "ullapool", false) >= 0)
        return view_as<int>(TFClass_DemoMan);

    if (StrContains(weapon, "minigun", false) >= 0 || StrContains(weapon, "natascha", false) >= 0 || StrContains(weapon, "tomislav", false) >= 0 || StrContains(weapon, "shotgun_hwg", false) >= 0 || StrContains(weapon, "fists", false) >= 0)
        return view_as<int>(TFClass_Heavy);

    if (StrContains(weapon, "sentry", false) >= 0 || StrContains(weapon, "obj_sentry", false) >= 0 || StrContains(weapon, "wrench", false) >= 0 || StrContains(weapon, "shotgun_primary", false) >= 0 || StrContains(weapon, "pistol", false) >= 0)
        return view_as<int>(TFClass_Engineer);

    if (StrContains(weapon, "scattergun", false) >= 0 || StrContains(weapon, "pistol_scout", false) >= 0 || StrContains(weapon, "bat", false) >= 0 || StrContains(weapon, "soda_popper", false) >= 0)
        return view_as<int>(TFClass_Scout);

    if (StrContains(weapon, "knife", false) >= 0 || StrContains(weapon, "revolver", false) >= 0 || StrContains(weapon, "ambassador", false) >= 0)
        return view_as<int>(TFClass_Spy);

    if (StrContains(weapon, "syringegun", false) >= 0 || StrContains(weapon, "bonesaw", false) >= 0 || StrContains(weapon, "crossbow", false) >= 0)
        return view_as<int>(TFClass_Medic);

    return 0;
}

void RememberActiveTeam(int client)
{
    if (!IsValidTrackedClient(client)) return;

    int team = GetClientTeam(client);

    if (team == 2 || team == 3)
    {
        g_lastActiveTeam[client] = team;
    }
}

void MarkCurrentClassSeen(int client)
{
    if (!IsValidTrackedClient(client)) return;

    int cls = GetTrackedClassIndex(client);
    AddClassSeen(client, cls);
}

void GetPrimaryClassName(int client, char[] buffer, int maxlen)
{
    int bestClass = GetTrackedClassIndex(client);
    int bestScore = -1;

    for (int c = 1; c < MAX_TF_CLASSES; c++)
    {
        int score =
            g_classKills[client][c] * 3 +
            g_classDamage[client][c] +
            g_classHealing[client][c] +
            g_classDeaths[client][c] +
            g_classAssists[client][c] +
            g_classHeadshots[client][c] * 4 +
            g_classCaptures[client][c] * 5 +
            g_classDefenses[client][c] * 3 +
            g_classSentryBuilds[client][c] * 2 +
            g_classTeleports[client][c] * 2 +
            g_classShotsFired[client][c] +
            g_classShotsHit[client][c];

        if (g_seenClass[client][c] && score <= 0)
        {
            score = 1;
        }

        if (score > bestScore)
        {
            bestScore = score;
            bestClass = c;
        }
    }

    if (bestClass <= 0 || bestClass >= MAX_TF_CLASSES)
    {
        bestClass = GetTrackedClassIndex(client);
    }

    GetTFClassName(view_as<TFClassType>(bestClass), buffer, maxlen);
}

void InferWinnerFromScores(char[] buffer, int maxlen)
{
    int red = GetTeamScore(2);
    int blu = GetTeamScore(3);

    if (red > blu)
    {
        strcopy(buffer, maxlen, "RED");
    }
    else if (blu > red)
    {
        strcopy(buffer, maxlen, "BLU");
    }
    else
    {
        strcopy(buffer, maxlen, "Unknown");
    }
}

void EscapeJson(const char[] input, char[] output, int maxlen)
{
    int out = 0;

    for (int i = 0; input[i] != '\0' && out < maxlen - 1; i++)
    {
        if (input[i] == '"' || input[i] == '\\')
        {
            if (out < maxlen - 2)
            {
                output[out++] = '\\';
                output[out++] = input[i];
            }
        }
        else if (input[i] == '\n' || input[i] == '\r')
        {
            output[out++] = ' ';
        }
        else
        {
            output[out++] = input[i];
        }
    }

    output[out] = '\0';
}

void GetTFClassName(TFClassType classType, char[] buffer, int maxlen)
{
    switch (classType)
    {
        case TFClass_Scout:
        {
            strcopy(buffer, maxlen, "Scout");
        }
        case TFClass_Sniper:
        {
            strcopy(buffer, maxlen, "Sniper");
        }
        case TFClass_Soldier:
        {
            strcopy(buffer, maxlen, "Soldier");
        }
        case TFClass_DemoMan:
        {
            strcopy(buffer, maxlen, "Demoman");
        }
        case TFClass_Medic:
        {
            strcopy(buffer, maxlen, "Medic");
        }
        case TFClass_Heavy:
        {
            strcopy(buffer, maxlen, "Heavy");
        }
        case TFClass_Pyro:
        {
            strcopy(buffer, maxlen, "Pyro");
        }
        case TFClass_Spy:
        {
            strcopy(buffer, maxlen, "Spy");
        }
        case TFClass_Engineer:
        {
            strcopy(buffer, maxlen, "Engineer");
        }
        default:
        {
            strcopy(buffer, maxlen, "Unknown");
        }
    }
}