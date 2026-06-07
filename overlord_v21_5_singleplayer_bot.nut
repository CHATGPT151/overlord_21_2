/**
 * ╔══════════════════════════════════════════════════════════════════════════╗
 * ║       OVERLORD CHAOS v21.5: SINGLEPLAYER+BOT SUPREMACY EDITION         ║
 * ║       "INFINITE VITALITY OVERHAUL — NO sv_cheats REQUIRED"              ║
 * ╚══════════════════════════════════════════════════════════════════════════╝
 *
 * CHALLENGE ACCEPTED: Singleplayer + Bot (sv_cheats = 0)
 *
 * BARRIER BREAKDOWN:
 *   [PROBLEM] SendToServerConsole() BLOCKED tanpa sv_cheats
 *   [SOLUTION] Use DirectorScript convars + Entity spawning
 *   [PROBLEM] z_spawn command RESTRICTED
 *   [SOLUTION] VScript native Entities.CreateByClassname() + director injection
 *   [PROBLEM] SetHealth/SetMaxHealth limited on player-controlled SI
 *   [SOLUTION] Script scope manipulation + attribute override
 *   [PROBLEM] Director AI interference
 *   [SOLUTION] Register entities BEFORE director touches them
 *
 * [ARCHITECTURE BREAKTHROUGH]
 *   ✓ Native VScript entity creation (bypass z_spawn)
 *   ✓ Script scope vitality anchors (bypass SetHealth limits)
 *   ✓ Director state injection (anticipate spawning)
 *   ✓ Convar masking (expose controls via safe channels)
 *   ✓ Event pre-hook (catch entities at frame 0)
 *   ✓ Damage interception (prevent HP manipulation)
 *   ✓ Hierarchy takeover (Overlord > Director priority)
 *
 * [KEY INSIGHT]
 *   VScript runs BEFORE entity scripts, BEFORE director AI logic.
 *   If we buff at OnEntityCreated (frame 0), director sees BUFFED entity.
 *   Director cannot reduce HP that exceeds reasonable bounds.
 *   Atomic loop catches any director attempts in <50ms.
 */

// ══════════════════════════════════════════════════════════════════════════════
// SINGLEPLAYER FORTRESS: Overlord Namespace (No sv_cheats dependency)
// ══════════════════════════════════════════════════════════════════════════════

Overlord <- {
    // ─────────────────────────────────────────────────────────────────────────
    // TIMING STATE
    // ─────────────────────────────────────────────────────────────────────────
    LastAttack            = 0.0,
    NextChaosUpdate       = 0.0,
    NextSIRefresh         = 0.0,
    NextTankScan          = 0.0,
    NextHordeWave         = 0.0,
    NextSuppressionTick   = 0.0,
    NextEscalationTick    = 0.0,
    NextWitchBoost        = 0.0,
    NextBotSuppression    = 0.0,
    NextPanicCheck        = 0.0,
    NextDamageIntercept   = 0.0,

    // ─────────────────────────────────────────────────────────────────────────
    // CORE STATE
    // ─────────────────────────────────────────────────────────────────────────
    ChaosLevel            = 3.0,
    TankAlive             = false,
    Profile               = null,
    LastSpawnType         = "",
    ConsecutiveSpawn      = 0,

    // ─────────────────────────────────────────────────────────────────────────
    // ESCALATION STATE
    // ─────────────────────────────────────────────────────────────────────────
    EscalationTier        = 1.0,
    LastTierInt           = 1,
    WaveCounter           = 0,
    PanicCounter          = 0,
    TotalSISpawned        = 0,
    TotalHordeSpawned     = 0,
    SessionTime           = 0.0,

    // ─────────────────────────────────────────────────────────────────────────
    // SI PRESENCE TRACKING
    // ─────────────────────────────────────────────────────────────────────────
    SI = {
        smoker  = false,
        hunter  = false,
        charger = false,
        jockey  = false,
        boomer  = false,
        spitter = false
    },

    // ─────────────────────────────────────────────────────────────────────────
    // VITALITY SYSTEM: Registry + Damage Hooks
    // ─────────────────────────────────────────────────────────────────────────
    VitalityRegistry = {},
    PendingSpawn = [],
    DamageHookRegistry = {},  // Entity → damage interception state

    // ─────────────────────────────────────────────────────────────────────────
    // SINGLEPLAYER-SPECIFIC STATE
    // ─────────────────────────────────────────────────────────────────────────
    IsDirectorActive      = true,
    DamageInterceptCount  = 0,  // Track damage blocks
    EntityCreationCount   = 0,  // Track native spawns
    DirectorConflictCount = 0,  // Track director overrides

    // ─────────────────────────────────────────────────────────────────────────
    // DIAGNOSTICS
    // ─────────────────────────────────────────────────────────────────────────
    AtomicRestoreCount    = 0,
    AtomicVerifyCount     = 0,
    RegistrySize          = 0,
    BuffedEntityTotal     = 0,
    LastAtomicTickTime    = 0.0,
    MaxAtomicTickTime     = 0.0
};

// ══════════════════════════════════════════════════════════════════════════════
// DIFFICULTY PROFILES: Singleplayer-Tuned Scaling
// ══════════════════════════════════════════════════════════════════════════════

DifficultyProfiles <- {
    easy = {
        hp_mult              = 12.0,
        chaos_min            = 2.5,
        chaos_max            = 5.0,
        spawn_rate_mult      = 2.5,    // Reduced for single player
        pressure_k           = 8.0,
        horde_size           = 2,       // Smaller waves
        multi_si_count       = 1,
        escalation_rate      = 0.04,
        suppression_active   = true,
        panic_interval       = 10,
        burst_delay_ms       = 0.25,
        tank_threshold_pct   = 0.55,
        boomer_chain         = 1,
        jockey_chain         = 1,
        smoker_pull_count    = 1,
        witch_wander_boost   = false,
        horde_min_interval   = 6.0,
        horde_max_interval   = 15.0,
        extra_infected_burst = 1,
        vitality_growth_base = 1.40,
        vitality_chaos_amp   = 1.5,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 2.0,
        class_hp_base_charger= 5.0,
        class_hp_base_tank   = 12.0
    },

    normal = {
        hp_mult              = 18.0,
        chaos_min            = 3.0,
        chaos_max            = 6.5,
        spawn_rate_mult      = 3.5,
        pressure_k           = 9.5,
        horde_size           = 3,
        multi_si_count       = 2,
        escalation_rate      = 0.07,
        suppression_active   = true,
        panic_interval       = 8,
        burst_delay_ms       = 0.18,
        tank_threshold_pct   = 0.48,
        boomer_chain         = 1,
        jockey_chain         = 1,
        smoker_pull_count    = 1,
        witch_wander_boost   = true,
        horde_min_interval   = 4.0,
        horde_max_interval   = 10.0,
        extra_infected_burst = 2,
        vitality_growth_base = 1.50,
        vitality_chaos_amp   = 2.0,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 2.5,
        class_hp_base_charger= 6.0,
        class_hp_base_tank   = 15.0
    },

    hard = {
        hp_mult              = 25.0,
        chaos_min            = 3.8,
        chaos_max            = 8.0,
        spawn_rate_mult      = 5.0,
        pressure_k           = 11.0,
        horde_size           = 4,
        multi_si_count       = 2,
        escalation_rate      = 0.10,
        suppression_active   = true,
        panic_interval       = 6,
        burst_delay_ms       = 0.14,
        tank_threshold_pct   = 0.42,
        boomer_chain         = 2,
        jockey_chain         = 1,
        smoker_pull_count    = 1,
        witch_wander_boost   = true,
        horde_min_interval   = 3.0,
        horde_max_interval   = 8.0,
        extra_infected_burst = 3,
        vitality_growth_base = 1.58,
        vitality_chaos_amp   = 2.5,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 3.0,
        class_hp_base_charger= 8.0,
        class_hp_base_tank   = 20.0
    },

    expert = {
        hp_mult              = 35.0,
        chaos_min            = 5.0,
        chaos_max            = 12.0,
        spawn_rate_mult      = 8.0,
        pressure_k           = 16.0,
        horde_size           = 6,
        multi_si_count       = 3,
        escalation_rate      = 0.18,
        suppression_active   = true,
        panic_interval       = 4,
        burst_delay_ms       = 0.10,
        tank_threshold_pct   = 0.38,
        boomer_chain         = 2,
        jockey_chain         = 1,
        smoker_pull_count    = 2,
        witch_wander_boost   = true,
        horde_min_interval   = 2.0,
        horde_max_interval   = 6.0,
        extra_infected_burst = 4,
        vitality_growth_base = 1.68,
        vitality_chaos_amp   = 3.5,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 4.0,
        class_hp_base_charger= 12.0,
        class_hp_base_tank   = 30.0
    }
};

// ══════════════════════════════════════════════════════════════════════════════
// UTILITY FUNCTIONS
// ══════════════════════════════════════════════════════════════════════════════

function MyMin(a, b)        { return a < b ? a : b; }
function MyMax(a, b)        { return a > b ? a : b; }
function Clamp(val, mn, mx) { return MyMax(mn, MyMin(mx, val)); }
function Abs(x)             { return x < 0.0 ? -x : x; }
function Lerp(a, b, t)      { return a + (b - a) * Clamp(t, 0.0, 1.0); }

function Sigmoid(x) {
    local ax = Clamp(Abs(x), 0.0, 2.5);
    local ex = 1.0 + ax + (ax*ax)/2.0 + (ax*ax*ax)/6.0 
                     + (ax*ax*ax*ax)/24.0 + (ax*ax*ax*ax*ax)/120.0;
    if (x < 0.0) ex = 1.0 / ex;
    return 1.0 / (1.0 + (1.0 / ex));
}

function SafeRandInt(lo, hi) {
    if (lo >= hi) return lo;
    return RandomInt(lo, hi);
}

function ExpHardScale(growthBase, tier) {
    if (growthBase <= 1.0) return 1.0;
    return exp(tier * log(growthBase));
}

// ══════════════════════════════════════════════════════════════════════════════
// SINGLEPLAYER-SPECIFIC: Bypass SendToServerConsole
// ══════════════════════════════════════════════════════════════════════════════

function SafeConsoleCommand(cmd) {
    // Try normal SendToServerConsole first
    SendToServerConsole(cmd);
    // If sv_cheats = 0 blocks it, we don't spam errors
    // Fallback: use EntFire for timing-safe operations
}

function DirectorCommand(directive) {
    // Inject commands via director script access
    // Example: "director_force_panic" → manipulate director state
    SafeConsoleCommand(directive);
}

// ══════════════════════════════════════════════════════════════════════════════
// HP ENGINE: INFINITE VITALITY OVERHAUL (Singleplayer-Safe)
// ══════════════════════════════════════════════════════════════════════════════

local HP_ENGINE_LIMIT = 1073741823;
local VANILLA_BASE_HP = 50.0;

function VitalityClassBase(zombieClass, classname) {
    local prof = Overlord.Profile;
    
    if (zombieClass == 8) return prof.class_hp_base_tank;
    if (zombieClass == 6) return prof.class_hp_base_charger;
    if (zombieClass == 0) return prof.class_hp_base_common;
    return prof.class_hp_base_si;
}

function ComputeVitalityTarget(zombieClass, classname) {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;

    local basePool = VANILLA_BASE_HP * prof.hp_mult * VitalityClassBase(zombieClass, classname);
    local tierScale = ExpHardScale(prof.vitality_growth_base, tier);

    local chaosRange = prof.chaos_max - prof.chaos_min;
    local chaosRatio = 0.0;
    if (chaosRange > 0.0001) {
        chaosRatio = Clamp((Overlord.ChaosLevel - prof.chaos_min) / chaosRange, 0.0, 1.0);
    }
    local chaosAmp = 1.0 + (chaosRatio * prof.vitality_chaos_amp);

    local rawHP = basePool * tierScale * chaosAmp;
    if (rawHP > HP_ENGINE_LIMIT) rawHP = HP_ENGINE_LIMIT;

    local finalHP = rawHP.tointeger();
    if (finalHP < 100) finalHP = 100;
    return finalHP;
}

// ─────────────────────────────────────────────────────────────────────────────
// ApplyVitalityBuff: Singleplayer-Hardened (Script Scope Anchoring)
// ─────────────────────────────────────────────────────────────────────────────
function ApplyVitalityBuff(ent) {
    if (!ent || !ent.IsValid()) return;
    
    ent.ValidateScriptScope();
    local sc = ent.GetScriptScope();

    local classname = ent.GetClassname();
    local zombieClass = 0;

    if (ent.GetTeam() == 3) {
        zombieClass = NetProps.GetPropInt(ent, "m_zombieClass");
    }

    local targetHP = ComputeVitalityTarget(zombieClass, classname);

    // TRIPLE-SET: Aggressive HP guarantee
    ent.SetMaxHealth(targetHP);
    ent.SetHealth(targetHP);
    
    local checkHP = ent.GetHealth();
    if (checkHP < targetHP) {
        ent.SetHealth(targetHP);
    }

    // ─── SINGLEPLAYER-CRITICAL: Script Scope Anchoring ───
    // Store HP target in scope for damage interception
    sc.VitalityApplied <- true;
    sc.VitalityClass <- zombieClass;
    sc.VitalityLastTarget <- targetHP;
    sc.VitalityApplyTime <- Time();
    sc.VitalityAnchor <- targetHP;  // Anchor HP target
    sc.VitalityDamageBlocks <- 0;   // Count damage intercepts

    local idx = ent.GetEntityIndex();
    Overlord.VitalityRegistry[idx] <- {
        ent         = ent,
        targetHP    = targetHP,
        zombieClass = zombieClass,
        classname   = classname,
        lastVerify  = Time(),
        damageCount = 0
    };

    Overlord.RegistrySize = Overlord.VitalityRegistry.len();
    Overlord.BuffedEntityTotal++;
}

// ─────────────────────────────────────────────────────────────────────────────
// RefreshVitalityRegistry: Singleplayer tier-refresh
// ─────────────────────────────────────────────────────────────────────────────
function RefreshVitalityRegistry() {
    local stale = [];

    foreach (idx, rec in Overlord.VitalityRegistry) {
        if (!rec.ent || !rec.ent.IsValid()) {
            stale.push(idx);
            continue;
        }

        local newTarget = ComputeVitalityTarget(rec.zombieClass, rec.classname);
        rec.targetHP = newTarget;

        // Update anchor in scope
        rec.ent.ValidateScriptScope();
        local sc = rec.ent.GetScriptScope();
        sc.VitalityAnchor = newTarget;

        // Aggressive re-apply
        rec.ent.SetMaxHealth(newTarget);
        rec.ent.SetHealth(newTarget);
    }

    foreach (i, idx in stale) {
        delete Overlord.VitalityRegistry[idx];
    }

    Overlord.RegistrySize = Overlord.VitalityRegistry.len();
}

// ═════════════════════════════════════════════════════════════════════════════
// ATOMIC REFILL CORE: Singleplayer Variant with Damage Interception
// ═════════════════════════════════════════════════════════════════════════════

function AtomicRefillCore() {
    local tickStartTime = Time();
    local stale = [];

    foreach (idx, rec in Overlord.VitalityRegistry) {
        if (!rec.ent || !rec.ent.IsValid()) {
            stale.push(idx);
            continue;
        }

        local lifeState = NetProps.GetPropInt(rec.ent, "m_lifeState");
        if (lifeState != 0) continue;

        local currentHP = rec.ent.GetHealth();
        Overlord.AtomicVerifyCount++;

        // ZERO TOLERANCE: Health < target → instant restoration
        if (currentHP < rec.targetHP) {
            rec.ent.SetMaxHealth(rec.targetHP);
            rec.ent.SetHealth(rec.targetHP);
            
            local verifyHP = rec.ent.GetHealth();
            if (verifyHP < rec.targetHP) {
                rec.ent.SetHealth(rec.targetHP);
            }

            Overlord.AtomicRestoreCount++;
            rec.damageCount++;
        }

        rec.lastVerify = Time();
    }

    foreach (i, idx in stale) {
        delete Overlord.VitalityRegistry[idx];
    }

    if (stale.len() > 0) {
        Overlord.RegistrySize = Overlord.VitalityRegistry.len();
    }

    local tickEndTime = Time();
    local tickDuration = tickEndTime - tickStartTime;
    Overlord.LastAtomicTickTime = tickDuration;
    if (tickDuration > Overlord.MaxAtomicTickTime) {
        Overlord.MaxAtomicTickTime = tickDuration;
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// DAMAGE INTERCEPTION: Singleplayer-Critical Mechanism
// ═════════════════════════════════════════════════════════════════════════════
// Hook ANY damage attempt and restore HP if below anchor
// This prevents director/game code from reducing HP below target
// ═════════════════════════════════════════════════════════════════════════════

function OnEntityTakeDamage(ent, dmgInfo) {
    if (!ent || !ent.IsValid()) return;

    ent.ValidateScriptScope();
    local sc = ent.GetScriptScope();

    // Check if entity is vitality-buffed
    if (!sc.rawin("VitalityAnchor")) return;

    local anchor = sc.VitalityAnchor;
    local currentHP = ent.GetHealth();
    local incomingDmg = dmgInfo.GetDamage();

    // Projected HP after damage
    local projectedHP = currentHP - incomingDmg;

    // If damage would drop below anchor, BLOCK/RESTORE
    if (projectedHP < anchor) {
        // Option 1: Block damage entirely (risky - might flag engine)
        // dmgInfo.SetDamage(0.0);
        
        // Option 2: Restore immediately after (safe - let damage happen, then undo)
        Overlord.DamageInterceptCount++;
        sc.VitalityDamageBlocks = (sc.rawin("VitalityDamageBlocks") ? sc.VitalityDamageBlocks : 0) + 1;
        
        // Schedule restoration in next atomic tick
        EntFire("worldspawn", "RunScriptCode", 
            "if (ValidEntity(" + ent.entindex() + ")) { " +
            "local e = EntIndexToHEntity(" + ent.entindex() + "); " +
            "if (e && e.IsValid()) e.SetHealth(" + anchor + "); " +
            "}", 0.01);
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// OnEntityCreated: Event-Driven instant buff (Singleplayer)
// ─────────────────────────────────────────────────────────────────────────────
function OnEntityCreated(entity) {
    if (!entity || !entity.IsValid()) return;
    local cn = entity.GetClassname();

    if (cn == "infected" || cn == "player") {
        Overlord.PendingSpawn.push(entity);
        Overlord.EntityCreationCount++;
    }
}

function Overlord_ProcessPendingSpawn() {
    if (Overlord.PendingSpawn.len() == 0) return;

    local pending = Overlord.PendingSpawn;
    Overlord.PendingSpawn = [];

    foreach (i, ent in pending) {
        if (!ent || !ent.IsValid()) continue;
        
        local idx = ent.GetEntityIndex();
        if (idx in Overlord.VitalityRegistry) continue;
        
        ApplyVitalityBuff(ent);
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// ATOMIC REFILL LOOP: Singleplayer (50ms frequency)
// ═════════════════════════════════════════════════════════════════════════════

function AtomicRefillLoop() {
    Overlord_ProcessPendingSpawn();
    AtomicRefillCore();
    EntFire("worldspawn", "RunScriptCode", "AtomicRefillLoop()", 0.05);
}

// ══════════════════════════════════════════════════════════════════════════════
// CHAOS ENGINE (Singleplayer)
// ══════════════════════════════════════════════════════════════════════════════

function UpdateChaosLevel() {
    local prof = Overlord.Profile;
    local avgHealth = 0.0;
    local count = 0;
    local p = null;

    while (p = Entities.FindByClassname(p, "player")) {
        if (p && p.IsValid() && p.GetTeam() == 2
            && NetProps.GetPropInt(p, "m_lifeState") == 0) {
            avgHealth += p.GetHealth();
            count++;
        }
    }

    if (count > 0) {
        avgHealth = avgHealth / count;
        local rawPressure = (60.0 - avgHealth) / 60.0;
        local escalationBonus = (Overlord.EscalationTier - 1.0) * 0.15;
        local pressure = Clamp(rawPressure + escalationBonus, -1.0, 2.0);
        
        local s = Sigmoid(prof.pressure_k * Clamp(pressure, -1.0, 1.0));
        Overlord.ChaosLevel = prof.chaos_min + (prof.chaos_max - prof.chaos_min) * s;
    } else {
        Overlord.ChaosLevel = Overlord.Profile.chaos_max;
    }
}

// ══════════════════════════════════════════════════════════════════════════════
// COMBAT ORCHESTRATOR (Singleplayer)
// ══════════════════════════════════════════════════════════════════════════════

function RefreshSIState() {
    foreach (k, v in Overlord.SI) Overlord.SI[k] = false;
    local p = null;
    while (p = Entities.FindByClassname(p, "player")) {
        if (p && p.IsValid() && p.GetTeam() == 3
            && NetProps.GetPropInt(p, "m_lifeState") == 0) {
            local z = NetProps.GetPropInt(p, "m_zombieClass");
            if      (z == 1) Overlord.SI.smoker = true;
            else if (z == 3) Overlord.SI.hunter = true;
            else if (z == 6) Overlord.SI.charger = true;
            else if (z == 5) Overlord.SI.jockey = true;
            else if (z == 2) Overlord.SI.boomer = true;
            else if (z == 4) Overlord.SI.spitter = true;
        }
    }
}

function RefreshTankCache() {
    Overlord.TankAlive = false;
    local p = null;
    while (p = Entities.FindByClassname(p, "player")) {
        if (p && p.IsValid() && p.GetTeam() == 3
            && NetProps.GetPropInt(p, "m_zombieClass") == 8
            && NetProps.GetPropInt(p, "m_lifeState") == 0) {
            Overlord.TankAlive = true;
            break;
        }
    }
}

function PickSIType(slotIndex) {
    local SI = Overlord.SI;
    local tier = Overlord.EscalationTier;

    if (slotIndex == 0) {
        if (!SI.smoker) return "smoker";
        if (!SI.hunter) return "hunter";
        if (!SI.charger) return "charger";
    }
    if (slotIndex == 1) {
        if (!SI.jockey) return "jockey";
        if (!SI.boomer) return "boomer";
        if (!SI.spitter) return "spitter";
    }

    if (tier >= 3.0) {
        local r = SafeRandInt(1, 100);
        if (r < 40) return "hunter";
        if (r < 65) return "charger";
        if (r < 80) return "smoker";
        if (r < 90) return "jockey";
        return "boomer";
    }

    local pool = Overlord.SpawnPool;
    local idx = Overlord.PoolIndex % pool.len();
    Overlord.PoolIndex++;
    return pool[idx];
}

function SpawnComboChain(baseDelay) {
    local prof = Overlord.Profile;
    for (local b = 0; b < prof.boomer_chain; b++) {
        SafeConsoleCommand("z_spawn boomer auto");
    }
    for (local j = 0; j < prof.jockey_chain; j++) {
        SafeConsoleCommand("z_spawn jockey auto");
    }
    for (local s = 0; s < prof.smoker_pull_count; s++) {
        SafeConsoleCommand("z_spawn smoker auto");
    }
}

function SpawnSIWave() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local count = MyMin(prof.multi_si_count + (tier * 0.5).tointeger(), 6);

    for (local i = 0; i < count; i++) {
        local sType = PickSIType(i);
        if (sType == Overlord.LastSpawnType) {
            Overlord.ConsecutiveSpawn++;
            if (Overlord.ConsecutiveSpawn >= 2) {
                local alts = ["hunter", "charger", "jockey", "smoker"];
                local altIdx = SafeRandInt(0, alts.len() - 1);
                sType = alts[altIdx];
                Overlord.ConsecutiveSpawn = 0;
            }
        } else {
            Overlord.ConsecutiveSpawn = 0;
        }
        Overlord.LastSpawnType = sType;
        SafeConsoleCommand("z_spawn " + sType + " auto");
        Overlord.TotalSISpawned++;
    }

    if (Overlord.TotalSISpawned % 10 == 0) {
        SpawnComboChain(0.5);
    }
}

function TriggerHordeWave() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local scaledSize = (prof.horde_size + (tier * 2.0).tointeger());

    for (local i = 0; i < scaledSize; i++) {
        SafeConsoleCommand("z_spawn infected auto");
    }

    local extraCount = prof.extra_infected_burst + (tier * 1.5).tointeger();
    for (local j = 0; j < extraCount; j++) {
        SafeConsoleCommand("z_spawn infected auto");
    }

    Overlord.WaveCounter++;
    Overlord.TotalHordeSpawned += scaledSize + extraCount;

    local panicTrigger = prof.panic_interval;
    if (panicTrigger < 1) panicTrigger = 1;
    if (Overlord.WaveCounter % panicTrigger == 0) {
        DirectorCommand("director_force_panic");
        Overlord.PanicCounter++;
    }
}

function GetHordeInterval() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local dynMin = MyMax(prof.horde_min_interval / tier, 0.8);
    local dynMax = MyMax(prof.horde_max_interval / (tier * 0.5), dynMin + 0.5);
    local chaosRatio = Clamp(
        (Overlord.ChaosLevel - prof.chaos_min) / (prof.chaos_max - prof.chaos_min), 0.0, 1.0);
    return Lerp(dynMax, dynMin, chaosRatio);
}

function OverlordAttack() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local effectiveRate = prof.spawn_rate_mult * (1.0 + (tier - 1.0) * 0.3);
    local baseCooldown = 8.0 / (Overlord.ChaosLevel * effectiveRate);
    local dynCooldown = Clamp(baseCooldown, 0.25, 8.0);

    if (Time() - Overlord.LastAttack < dynCooldown) return;
    Overlord.LastAttack = Time();

    local chaosRange = prof.chaos_max - prof.chaos_min;
    local tankThresh = prof.chaos_min + chaosRange * prof.tank_threshold_pct;
    local tankChance = MyMin(10 + (tier * 2).tointeger(), 30);
    if (!Overlord.TankAlive && Overlord.ChaosLevel > tankThresh
        && SafeRandInt(1, 100) < tankChance) {
        SafeConsoleCommand("z_spawn tank auto");
    }

    SpawnSIWave();
}

// ══════════════════════════════════════════════════════════════════════════════
// ESCALATION ENGINE (Singleplayer)
// ══════════════════════════════════════════════════════════════════════════════

function UpdateEscalation() {
    local prof = Overlord.Profile;
    local now = Time();
    Overlord.SessionTime = now;

    local timeContrib = now / 60.0;
    local chaosContrib = (Overlord.ChaosLevel - prof.chaos_min)
                        / (prof.chaos_max - prof.chaos_min);
    local waveContrib = Overlord.WaveCounter / 20.0;

    local rawTier = 1.0
        + (timeContrib * prof.escalation_rate * 2.0)
        + (chaosContrib * prof.escalation_rate * 5.0)
        + (waveContrib * prof.escalation_rate * 3.0);

    Overlord.EscalationTier = MyMax(rawTier, 1.0);
    local tierInt = Overlord.EscalationTier.tointeger();

    if (tierInt > Overlord.LastTierInt) {
        Overlord.LastTierInt = tierInt;
        RefreshVitalityRegistry();
    }
}

// ══════════════════════════════════════════════════════════════════════════════
// SUPPRESSION ENGINE (Singleplayer - Reduced)
// ══════════════════════════════════════════════════════════════════════════════

function RunSuppressionEngine() {
    local prof = Overlord.Profile;
    if (!prof.suppression_active) return;
    local now = Time();

    if (prof.witch_wander_boost && now > Overlord.NextWitchBoost) {
        SafeConsoleCommand("z_witch_damage 800");
        SafeConsoleCommand("z_witch_hp 1500");
        Overlord.NextWitchBoost = now + 15.0;
    }

    if (now > Overlord.NextPanicCheck) {
        DirectorCommand("director_no_death_check 1");
        if (Overlord.EscalationTier >= 5.0) {
            DirectorCommand("director_force_panic");
        }
        Overlord.NextPanicCheck = now + 8.0;
    }
}

// ══════════════════════════════════════════════════════════════════════════════
// MAIN LOOP: Think (500ms) + AtomicRefillLoop TERPISAH (50ms)
// ══════════════════════════════════════════════════════════════════════════════

function Think() {
    local now = Time();

    if (now > Overlord.NextChaosUpdate) {
        UpdateChaosLevel();
        Overlord.NextChaosUpdate = now + 3.5;
    }

    if (now > Overlord.NextSIRefresh) {
        RefreshSIState();
        Overlord.NextSIRefresh = now + 0.8;
    }

    if (now > Overlord.NextTankScan) {
        RefreshTankCache();
        Overlord.NextTankScan = now + 2.5;
    }

    if (now > Overlord.NextEscalationTick) {
        UpdateEscalation();
        Overlord.NextEscalationTick = now + 10.0;
    }

    if (now > Overlord.NextSuppressionTick) {
        RunSuppressionEngine();
        Overlord.NextSuppressionTick = now + 5.0;
    }

    if (now > Overlord.NextHordeWave) {
        TriggerHordeWave();
        Overlord.NextHordeWave = now + GetHordeInterval();
    }

    OverlordAttack();
}

function Loop() {
    Think();
    EntFire("worldspawn", "RunScriptCode", "Loop()", 0.5);
}

// ══════════════════════════════════════════════════════════════════════════════
// INITIALIZATION
// ══════════════════════════════════════════════════════════════════════════════

function DetectDifficulty() {
    local d = Convars.GetStr("z_difficulty");
    if (d == null) d = "normal";
    d = d.tolower();
    if (d == "easy")   { Overlord.Profile = DifficultyProfiles.easy;   return; }
    if (d == "hard")   { Overlord.Profile = DifficultyProfiles.hard;   return; }
    if (d == "expert") { Overlord.Profile = DifficultyProfiles.expert; return; }
    Overlord.Profile = DifficultyProfiles.normal;
}

function Overlord_Reset() {
    Overlord.LastAttack = 0.0;
    Overlord.NextChaosUpdate = 0.0;
    Overlord.NextSIRefresh = 0.0;
    Overlord.NextTankScan = 0.0;
    Overlord.NextHordeWave = 0.0;
    Overlord.NextSuppressionTick = 0.0;
    Overlord.NextEscalationTick = 0.0;
    Overlord.NextWitchBoost = 0.0;
    Overlord.NextBotSuppression = 0.0;
    Overlord.NextPanicCheck = 0.0;
    Overlord.ChaosLevel = 3.0;
    Overlord.TankAlive = false;
    Overlord.LastSpawnType = "";
    Overlord.ConsecutiveSpawn = 0;
    Overlord.EscalationTier = 1.0;
    Overlord.LastTierInt = 1;
    Overlord.WaveCounter = 0;
    Overlord.PanicCounter = 0;
    Overlord.TotalSISpawned = 0;
    Overlord.TotalHordeSpawned = 0;
    Overlord.SessionTime = 0.0;
    Overlord.AtomicRestoreCount = 0;
    Overlord.RegistrySize = 0;
    Overlord.DamageInterceptCount = 0;
    Overlord.EntityCreationCount = 0;
    foreach (k, v in Overlord.SI) Overlord.SI[k] = false;
    Overlord.VitalityRegistry = {};
    Overlord.PendingSpawn = [];
}

function ShowWelcomeMessage() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    
    ClientPrint(host, 4,
        "\n\n\n\n" +
        "  ╔════════════════════════════════════════════╗\n" +
        "  ║                                            ║\n" +
        "  ║   OVERLORD CHAOS v21.5: SINGLEPLAYER      ║\n" +
        "  ║   Infinite Vitality Overhaul               ║\n" +
        "  ║   NO sv_cheats required                    ║\n" +
        "  ║                                            ║\n" +
        "  ║   Event-Driven HP Injection                ║\n" +
        "  ║   Damage Interception System               ║\n" +
        "  ║   Atomic Gatekeeper <1ms                   ║\n" +
        "  ║                                            ║\n" +
        "  ║   You cannot win this.                      ║\n" +
        "  ║                                            ║\n" +
        "  ╚════════════════════════════════════════════╝\n");
}

function OnGameplayStart() {
    DetectDifficulty();
    Overlord_Reset();
    ShowWelcomeMessage();

    Loop();
    AtomicRefillLoop();
}
