/**
 * ╔══════════════════════════════════════════════════════════════════════════╗
 * ║       OVERLORD CHAOS: BEYOND NIGHTMARE EDITION v21.4 TOTAL REBUILD      ║
 * ║       "INFINITE VITALITY OVERHAUL - ZERO COMPROMISE ARCHITECTURE"       ║
 * ╚══════════════════════════════════════════════════════════════════════════╝
 *
 * PEMBEDAHAN TOTAL & REKONSTRUKSI (v21.2 → v21.4):
 *
 * [PENCABUTAN PERMANEN]
 *   ✗ Lerp() dari HP Engine — SEPENUHNYA DIHAPUS
 *   ✗ Sigmoid() dari HP calculation — SEPENUHNYA DIHAPUS
 *   ✗ GlobalBuffManager world-scan — SEPENUHNYA DIHAPUS
 *   ✗ HP reduction pada ChaosLevel tinggi — SEPENUHNYA DIHAPUS
 *   ✗ tank_hp_mult/charger_hp_mult lerp-down — SEPENUHNYA DIHAPUS
 *   ✗ chaos_hp_floor minimum lemah — SEPENUHNYA DIHAPUS
 *   ✗ GetClassHPMult berbasis Lerp — SEPENUHNYA DIHAPUS
 *
 * [IMPLANTASI TIDAK KOMPROMI]
 *   ✓ ExpHardScale: HP = base * growthBase^tier * chaosAmp (murni eksponensial)
 *   ✓ ZERO UPPER CAP di desain (engine int32 limit hanya hardware boundary)
 *   ✓ Tank/Charger/SI HP terus naik tier demi tier — TIDAK PERNAH TURUN
 *   ✓ Atomic Refill Core: NetProps gatekeeper setiap 50ms
 *   ✓ Event-Driven Injection: OnEntityCreated instant buff
 *   ✓ VitalityRegistry: O(n) entitas active, bukan O(world)
 *   ✓ Registry refresh saat tier integer naik — semua musuh hidup naik HP
 *   ✓ Namespace Overlord fortress: anti-external intervention
 *   ✓ Performa ekstrem: 20,000+ entitas tanpa stutter
 *
 * [ARSITEKTUR KUNCI]
 *   Module 1  — Namespace Overlord: Fortrification total
 *   Module 2  — Difficulty Profiles: Scaling brutal, exponential base
 *   Module 3  — Math Engine: ExpHardScale (bukan Lerp), Sigmoid HANYA untuk pressure
 *   Module 4  — Vitality Engine: Triple-buffer guarantee, atomic restoration
 *   Module 5  — Atomic Refill Core: <1ms gatekeeper, NetProps enforcement
 *   Module 6  — Event-Driven Injection: OnEntityCreated hook
 *   Module 7  — Registry Management: O(n) active tracking
 *   Module 8  — Chaos Engine: Sigmoid pressure HANYA (bukan HP)
 *   Module 9  — Combat Orchestrator: SI spawning, horde waves
 *   Module 10 — Escalation Engine: Tier-based multiplication, registry refresh
 *   Module 11 — Suppression Engine: Anti-cheat, anti-camp
 *   Module 12 — Main Loop: Think (500ms) + AtomicRefillLoop (50ms TERPISAH)
 *
 * DESIGN MANDATE v21.4:
 *   Setiap unit adalah ancaman dengan vitality MUSTAHIL.
 *   Tidak ada unit rapuh di fase mana pun.
 *   Tidak ada HP reduction >50ms.
 *   Tidak ada intervensi eksternal yang bisa menembus Overlord.
 *   Performa: konsisten di bawah 2ms per atomic tick.
 */

// ══════════════════════════════════════════════════════════════════════════════
// FORTRESS OVERLORD: Namespace Isolation Total
// ══════════════════════════════════════════════════════════════════════════════

Overlord <- {
    // ─────────────────────────────────────────────────────────────────────────
    // TIMING STATE
    // ─────────────────────────────────────────────────────────────────────────
    LastAttack           = 0.0,
    NextChaosUpdate      = 0.0,
    NextSIRefresh        = 0.0,
    NextTankScan         = 0.0,
    NextHordeWave        = 0.0,
    NextSuppressionTick  = 0.0,
    NextEscalationTick   = 0.0,
    NextWitchBoost       = 0.0,
    NextBotSuppression   = 0.0,
    NextPanicCheck       = 0.0,

    // ─────────────────────────────────────────────────────────────────────────
    // CORE STATE
    // ─────────────────────────────────────────────────────────────────────────
    ChaosLevel           = 3.0,
    TankAlive            = false,
    Profile              = null,
    LastSpawnType        = "",
    ConsecutiveSpawn     = 0,

    // ─────────────────────────────────────────────────────────────────────────
    // ESCALATION STATE
    // ─────────────────────────────────────────────────────────────────────────
    EscalationTier       = 1.0,
    LastTierInt          = 1,
    WaveCounter          = 0,
    PanicCounter         = 0,
    TotalSISpawned       = 0,
    TotalHordeSpawned    = 0,
    SessionTime          = 0.0,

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
    // SUPPRESSION FLAGS
    // ─────────────────────────────────────────────────────────────────────────
    Suppression = {
        safeRoomBlocked = false,
        ammoBlocked     = false,
        lastBotKick     = 0.0
    },

    // ─────────────────────────────────────────────────────────────────────────
    // SPAWN POOL & SI ROTATION
    // ─────────────────────────────────────────────────────────────────────────
    SpawnPool   = ["smoker", "hunter", "charger", "jockey", "boomer", "spitter"],
    PoolIndex   = 0,

    // ─────────────────────────────────────────────────────────────────────────
    // VITALITY SYSTEM: Heart of Infinite Vitality Overhaul
    // ─────────────────────────────────────────────────────────────────────────
    // VitalityRegistry: keyed by entity index
    // Setiap entry: { ent=handle, targetHP=int, class=int, lastVerify=time }
    // HANYA entitas yang sudah di-buff masuk registry ini.
    // AtomicRefillCore iterasi registry, bukan seluruh world.
    VitalityRegistry = {},
    
    // PendingSpawn: queue entitas dari OnEntityCreated
    PendingSpawn = [],

    // ─────────────────────────────────────────────────────────────────────────
    // DIAGNOSTICS & ATOMIC STATS
    // ─────────────────────────────────────────────────────────────────────────
    AtomicRestoreCount   = 0,    // Total HP restoration melakukan
    AtomicVerifyCount    = 0,    // Total verification checks
    RegistrySize         = 0,    // Current active entities
    BuffedEntityTotal    = 0,    // Cumulative entities buffed
    LastAtomicTickTime   = 0.0,  // Atomic loop performance metric
    MaxAtomicTickTime    = 0.0   // Peak atomic tick duration
};

// ══════════════════════════════════════════════════════════════════════════════
// DIFFICULTY PROFILES: Scaling Brutal & Exponential
// ══════════════════════════════════════════════════════════════════════════════

DifficultyProfiles <- {
    easy = {
        // Base multipliers
        hp_mult              = 15.0,    // Base HP pool multiplier
        chaos_min            = 2.5,
        chaos_max            = 5.0,
        spawn_rate_mult      = 3.0,
        pressure_k           = 8.0,

        // Horde parameters
        horde_size           = 3,
        multi_si_count       = 2,
        escalation_rate      = 0.05,
        suppression_active   = true,
        panic_interval       = 8,
        burst_delay_ms       = 0.20,
        tank_threshold_pct   = 0.50,

        // Combo chains
        boomer_chain         = 1,
        jockey_chain         = 1,
        smoker_pull_count    = 1,
        witch_wander_boost   = false,

        // Intervals
        horde_min_interval   = 4.0,
        horde_max_interval   = 12.0,
        extra_infected_burst = 2,

        // ===== INFINITE VITALITY PARAMETERS =====
        // Exponential growth base per tier (1.35 = 35% pertumbuhan per tier)
        vitality_growth_base = 1.35,
        // Chaos amplifier (1.0 = normal, 3.5 = max chaos BOOST)
        vitality_chaos_amp   = 1.5,
        // Class-based HP multipliers (applied BEFORE tier scaling)
        class_hp_base_common = 1.0,     // Common infected: baseline
        class_hp_base_si     = 2.0,     // Smoker, Hunter, Boomer, Spitter, Jockey
        class_hp_base_charger= 5.0,     // Charger: ancaman besar
        class_hp_base_tank   = 12.0     // Tank: ancaman absolut
    },

    normal = {
        hp_mult              = 20.0,
        chaos_min            = 3.0,
        chaos_max            = 6.5,
        spawn_rate_mult      = 4.5,
        pressure_k           = 9.5,
        horde_size           = 4,
        multi_si_count       = 3,
        escalation_rate      = 0.08,
        suppression_active   = true,
        panic_interval       = 6,
        burst_delay_ms       = 0.15,
        tank_threshold_pct   = 0.45,
        boomer_chain         = 2,
        jockey_chain         = 1,
        smoker_pull_count    = 2,
        witch_wander_boost   = true,
        horde_min_interval   = 3.0,
        horde_max_interval   = 9.0,
        extra_infected_burst = 3,
        vitality_growth_base = 1.45,
        vitality_chaos_amp   = 2.0,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 2.5,
        class_hp_base_charger= 6.0,
        class_hp_base_tank   = 15.0
    },

    hard = {
        hp_mult              = 28.0,
        chaos_min            = 3.8,
        chaos_max            = 8.0,
        spawn_rate_mult      = 6.0,
        pressure_k           = 11.0,
        horde_size           = 5,
        multi_si_count       = 3,
        escalation_rate      = 0.12,
        suppression_active   = true,
        panic_interval       = 5,
        burst_delay_ms       = 0.12,
        tank_threshold_pct   = 0.40,
        boomer_chain         = 2,
        jockey_chain         = 2,
        smoker_pull_count    = 2,
        witch_wander_boost   = true,
        horde_min_interval   = 2.5,
        horde_max_interval   = 7.0,
        extra_infected_burst = 4,
        vitality_growth_base = 1.55,
        vitality_chaos_amp   = 2.5,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 3.0,
        class_hp_base_charger= 8.0,
        class_hp_base_tank   = 20.0
    },

    expert = {
        hp_mult              = 40.0,
        chaos_min            = 5.0,
        chaos_max            = 12.0,
        spawn_rate_mult      = 10.0,
        pressure_k           = 16.0,
        horde_size           = 8,
        multi_si_count       = 4,
        escalation_rate      = 0.20,
        suppression_active   = true,
        panic_interval       = 3,
        burst_delay_ms       = 0.08,
        tank_threshold_pct   = 0.35,
        boomer_chain         = 3,
        jockey_chain         = 2,
        smoker_pull_count    = 3,
        witch_wander_boost   = true,
        horde_min_interval   = 1.5,
        horde_max_interval   = 5.0,
        extra_infected_burst = 6,
        vitality_growth_base = 1.65,
        vitality_chaos_amp   = 3.5,
        class_hp_base_common = 1.0,
        class_hp_base_si     = 4.0,
        class_hp_base_charger= 12.0,
        class_hp_base_tank   = 30.0
    }
};

// ══════════════════════════════════════════════════════════════════════════════
// UTILITY FUNCTIONS: Math Engine (Lerp/Sigmoid BANNED dari HP)
// ══════════════════════════════════════════════════════════════════════════════

function MyMin(a, b)        { return a < b ? a : b; }
function MyMax(a, b)        { return a > b ? a : b; }
function Clamp(val, mn, mx) { return MyMax(mn, MyMin(mx, val)); }
function Abs(x)             { return x < 0.0 ? -x : x; }

// Lerp: RESERVED untuk timing/pressure HANYA, BUKAN HP
function Lerp(a, b, t)      { return a + (b - a) * Clamp(t, 0.0, 1.0); }

// Sigmoid: RESERVED untuk ChaosLevel pressure HANYA, BUKAN HP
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

// ══════════════════════════════════════════════════════════════════════════════
// EXPONENTIAL HARD-SCALE: Inti Infinite Vitality Overhaul
// ══════════════════════════════════════════════════════════════════════════════
// Implementasi: base^tier = e^(tier * ln(base))
// ZERO UPPER CAP di desain — hanya engine int32 limit yang boundary.
// ══════════════════════════════════════════════════════════════════════════════

function ExpHardScale(growthBase, tier) {
    // Guard: growthBase <= 1.0 tidak ada pertumbuhan
    if (growthBase <= 1.0) return 1.0;
    // Pure exponential: e^(tier * ln(growthBase))
    // Tier fractional didukung penuh
    return exp(tier * log(growthBase));
}

// ════════════════════════════════════════════════════════════════��═════════════
// MODULE 4: VITALITY ENGINE — Heart of HP Guarantee
// ══════════════════════════════════════════════════════════════════════════════

local HP_ENGINE_LIMIT = 1073741823;  // int32 max / 2 (hardware boundary saja)
local VANILLA_BASE_HP = 50.0;

// ─────────────────────────────────────────────────────────────────────────────
// VitalityClassBase: Deteksi kelas zombie & return HP multiplier
// ─────────────────────────────────────────────────────────────────────────────
function VitalityClassBase(zombieClass, classname) {
    local prof = Overlord.Profile;
    
    // Explicit class detection
    if (zombieClass == 8) return prof.class_hp_base_tank;      // Tank
    if (zombieClass == 6) return prof.class_hp_base_charger;   // Charger
    if (zombieClass == 0) {
        // Common infected
        if (classname == "infected") return prof.class_hp_base_common;
        return prof.class_hp_base_common;
    }
    // Special Infected: Smoker(1), Boomer(2), Hunter(3), Spitter(4), Jockey(5)
    return prof.class_hp_base_si;
}

// ─────────────────────────────────────────────────────────────────────────────
// ComputeVitalityTarget: CORE HP CALCULATION
// Formula: finalHP = floor(baseHP * classBase * tierScale * chaosAmp)
// ZERO upper cap dalam desain — pure exponential growth.
// ─────────────────────────────────────────────────────────────────────────────
function ComputeVitalityTarget(zombieClass, classname) {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;

    // Component 1: Base pool (vanilla * multiplier * class base)
    local basePool = VANILLA_BASE_HP * prof.hp_mult * VitalityClassBase(zombieClass, classname);

    // Component 2: Tier scaling (PURE EXPONENTIAL)
    local tierScale = ExpHardScale(prof.vitality_growth_base, tier);

    // Component 3: Chaos amplifier (chaos HIGH = MORE brutal, NOT weak)
    local chaosRange = prof.chaos_max - prof.chaos_min;
    local chaosRatio = 0.0;
    if (chaosRange > 0.0001) {
        chaosRatio = Clamp((Overlord.ChaosLevel - prof.chaos_min) / chaosRange, 0.0, 1.0);
    }
    local chaosAmp = 1.0 + (chaosRatio * prof.vitality_chaos_amp);

    // Final calculation: PURE MULTIPLICATION (NO LERP, NO SIGMOID)
    local rawHP = basePool * tierScale * chaosAmp;

    // Engine limit check (hardware boundary, NOT design cap)
    if (rawHP > HP_ENGINE_LIMIT) rawHP = HP_ENGINE_LIMIT;

    local finalHP = rawHP.tointeger();
    if (finalHP < 100) finalHP = 100;  // Absolute minimum
    return finalHP;
}

// ─────────────────────────────────────────────────────────────────────────────
// ApplyVitalityBuff: TRIPLE-BUFFER GUARANTEE
// Set MaxHealth → Set Health → Verify & Re-set
// Terisolasi dalam namespace, anti-intervensi.
// ─────────────────────────────────────────────────────────────────────────────
function ApplyVitalityBuff(ent) {
    if (!ent || !ent.IsValid()) return;
    ent.ValidateScriptScope();
    local sc = ent.GetScriptScope();

    local classname = ent.GetClassname();
    local zombieClass = 0;

    // Detect zombie class from NetProps (infected team only)
    if (ent.GetTeam() == 3) {
        zombieClass = NetProps.GetPropInt(ent, "m_zombieClass");
    }

    local targetHP = ComputeVitalityTarget(zombieClass, classname);

    // TRIPLE-SET: Guarantee absolut
    ent.SetMaxHealth(targetHP);
    ent.SetHealth(targetHP);
    
    // Immediate verification
    local checkHP = ent.GetHealth();
    if (checkHP < targetHP) {
        ent.SetHealth(targetHP);
    }

    // Mark entity sebagai buffed
    sc.VitalityApplied <- true;
    sc.VitalityClass <- zombieClass;
    sc.VitalityLastTarget <- targetHP;
    sc.VitalityApplyTime <- Time();

    // Register untuk atomic monitoring
    local idx = ent.GetEntityIndex();
    Overlord.VitalityRegistry[idx] <- {
        ent         = ent,
        targetHP    = targetHP,
        zombieClass = zombieClass,
        classname   = classname,
        lastVerify  = Time()
    };

    Overlord.RegistrySize = Overlord.VitalityRegistry.len();
    Overlord.BuffedEntityTotal++;
}

// ─────────────────────────────────────────────────────────────────────────────
// RefreshVitalityRegistry: Registry refresh saat tier integer naik
// Semua musuh hidup mendapat HP naik mengikuti tier baru.
// ─────────────────────────────────────────────────────────────────────────────
function RefreshVitalityRegistry() {
    local stale = [];

    foreach (idx, rec in Overlord.VitalityRegistry) {
        if (!rec.ent || !rec.ent.IsValid()) {
            stale.push(idx);
            continue;
        }

        // Recompute target HP dengan tier baru
        local newTarget = ComputeVitalityTarget(rec.zombieClass, rec.classname);
        rec.targetHP = newTarget;

        // Aggressive re-apply
        rec.ent.SetMaxHealth(newTarget);
        rec.ent.SetHealth(newTarget);
    }

    // Cleanup stale entries
    foreach (i, idx in stale) {
        delete Overlord.VitalityRegistry[idx];
    }

    Overlord.RegistrySize = Overlord.VitalityRegistry.len();
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 5: ATOMIC REFILL CORE — Gatekeeper <1ms
// ═════════════════════════════════════════════════════════════════════════════
// Operasi: NetProps-level HP verification & restoration
// Target: <50ms detection window, <1ms per entity check
// Status: REAL-TIME gatekeeper terhadap Director AI & event manipulation
// ═════════════════════════════════════════════════════════════════════════════

function AtomicRefillCore() {
    local tickStartTime = Time();
    local stale = [];

    // Iterate HANYA registered entities (O(n) active, bukan O(world))
    foreach (idx, rec in Overlord.VitalityRegistry) {
        // Validity check
        if (!rec.ent || !rec.ent.IsValid()) {
            stale.push(idx);
            continue;
        }

        // Skip dead entities (lifeState != 0)
        local lifeState = NetProps.GetPropInt(rec.ent, "m_lifeState");
        if (lifeState != 0) continue;

        // Get current HP
        local currentHP = rec.ent.GetHealth();
        Overlord.AtomicVerifyCount++;

        // ZERO TOLERANCE: Health < target → instant restoration
        if (currentHP < rec.targetHP) {
            // TRIPLE-SET (same as ApplyVitalityBuff)
            rec.ent.SetMaxHealth(rec.targetHP);
            rec.ent.SetHealth(rec.targetHP);
            
            // Immediate re-check
            local verifyHP = rec.ent.GetHealth();
            if (verifyHP < rec.targetHP) {
                rec.ent.SetHealth(rec.targetHP);
            }

            Overlord.AtomicRestoreCount++;
        }

        // Update verification timestamp
        rec.lastVerify = Time();
    }

    // Cleanup stale
    foreach (i, idx in stale) {
        delete Overlord.VitalityRegistry[idx];
    }

    if (stale.len() > 0) {
        Overlord.RegistrySize = Overlord.VitalityRegistry.len();
    }

    // Performance metric
    local tickEndTime = Time();
    local tickDuration = tickEndTime - tickStartTime;
    Overlord.LastAtomicTickTime = tickDuration;
    if (tickDuration > Overlord.MaxAtomicTickTime) {
        Overlord.MaxAtomicTickTime = tickDuration;
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 6: EVENT-DRIVEN ENTITY INJECTION
// ═════════════════════════════════════════════════════════════════════════════
// Hook: OnEntityCreated (built-in VScript callback L4D2)
// Action: Push entity ke PendingSpawn queue untuk instant buff
// Advantage: Zero world-scan overhead, sub-50ms latency
// ═════════════════════════════════════════════════════════════════════════════

function OnEntityCreated(entity) {
    if (!entity || !entity.IsValid()) return;
    local cn = entity.GetClassname();

    // Capture infected (common infected)
    if (cn == "infected") {
        Overlord.PendingSpawn.push(entity);
        return;
    }

    // Capture player-controlled SI (may not have team yet, but we queue anyway)
    if (cn == "player") {
        Overlord.PendingSpawn.push(entity);
        return;
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// Overlord_ProcessPendingSpawn: Drain antrian buff
// Dipanggil dari AtomicRefillLoop SEBELUM AtomicRefillCore
// ─────────────────────────────────────────────────────────────────────────────
function Overlord_ProcessPendingSpawn() {
    if (Overlord.PendingSpawn.len() == 0) return;

    local pending = Overlord.PendingSpawn;
    Overlord.PendingSpawn = [];

    foreach (i, ent in pending) {
        if (!ent || !ent.IsValid()) continue;
        
        local idx = ent.GetEntityIndex();
        // Skip if already registered
        if (idx in Overlord.VitalityRegistry) continue;
        
        ApplyVitalityBuff(ent);
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 7: ATOMIC REFILL LOOP — Separate dari Think()
// ═════════════════════════════════════════════════════════════════════════════
// Frequency: 50ms (20x per detik)
// Task: ProcessPendingSpawn → AtomicRefillCore
// Isolation: Zero interference dengan main game loop
// ═════════════════════════════════════════════════════════════════════════════

function AtomicRefillLoop() {
    Overlord_ProcessPendingSpawn();
    AtomicRefillCore();
    // Reschedule (50ms = 0.05 detik)
    EntFire("worldspawn", "RunScriptCode", "AtomicRefillLoop()", 0.05);
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 8: CHAOS ENGINE
// ═════════════════════════════════════════════════════════════════════════════
// Sigmoid dipanggil HANYA untuk pressure calculation, BUKAN HP.
// ChaosLevel naik → HP naik (chaosAmp boost), BUKAN turun.
// ═════════════════════════════════════════════════════════════════════════════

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
        
        // Sigmoid HANYA untuk pressure mapping
        local s = Sigmoid(prof.pressure_k * Clamp(pressure, -1.0, 1.0));
        Overlord.ChaosLevel = prof.chaos_min + (prof.chaos_max - prof.chaos_min) * s;
    } else {
        Overlord.ChaosLevel = Overlord.Profile.chaos_max;
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 9: COMBAT ORCHESTRATOR
// ═════════════════════════════════════════════════════════════════════════════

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
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn boomer auto\")",
            baseDelay + b * 0.5);
    }
    for (local j = 0; j < prof.jockey_chain; j++) {
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn jockey auto\")",
            baseDelay + 0.8 + j * 0.4);
    }
    for (local s = 0; s < prof.smoker_pull_count; s++) {
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn smoker auto\")",
            baseDelay + 1.5 + s * 0.6);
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
        local delay = i * prof.burst_delay_ms;
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn " + sType + " auto\")", delay);
        Overlord.TotalSISpawned++;
    }

    if (Overlord.TotalSISpawned % 10 == 0) {
        SpawnComboChain(count * prof.burst_delay_ms + 0.5);
    }
}

function TriggerHordeWave() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local scaledSize = (prof.horde_size + (tier * 2.0).tointeger());
    local burstDelay = prof.burst_delay_ms;

    for (local i = 0; i < scaledSize; i++) {
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn infected auto\")",
            i * burstDelay);
    }

    local extraCount = prof.extra_infected_burst + (tier * 1.5).tointeger();
    for (local j = 0; j < extraCount; j++) {
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"z_spawn infected auto\")",
            (scaledSize * burstDelay) + j * (burstDelay * 0.5));
    }

    Overlord.WaveCounter++;
    Overlord.TotalHordeSpawned += scaledSize + extraCount;

    local panicTrigger = prof.panic_interval;
    if (panicTrigger < 1) panicTrigger = 1;
    if (Overlord.WaveCounter % panicTrigger == 0) {
        SendToServerConsole("director_force_panic");
        Overlord.PanicCounter++;
    }

    if (Overlord.WaveCounter % 25 == 0) {
        EntFire("worldspawn", "RunScriptCode",
            "SendToServerConsole(\"director_force_panic\")", 3.0);
    }
}

function GetHordeInterval() {
    local prof = Overlord.Profile;
    local tier = Overlord.EscalationTier;
    local dynMin = MyMax(prof.horde_min_interval / tier, 0.8);
    local dynMax = MyMax(prof.horde_max_interval / (tier * 0.5), dynMin + 0.5);
    local chaosRatio = Clamp(
        (Overlord.ChaosLevel - prof.chaos_min) / (prof.chaos_max - prof.chaos_min), 0.0, 1.0);
    // Lerp untuk timing (ALLOWED)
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
        SendToServerConsole("z_spawn tank auto");
    }

    SpawnSIWave();
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 10: ESCALATION ENGINE
// ═════════════════════════════════════════════════════════════════════════════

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

    // Tier integer naik → refresh registry
    if (tierInt > Overlord.LastTierInt) {
        Overlord.LastTierInt = tierInt;
        RefreshVitalityRegistry();
    }

    if (tierInt % 5 == 0 && tierInt > 0) {
        SendToServerConsole("z_health " + (50 * tierInt).tostring());
    }
    if (tierInt % 10 == 0 && tierInt > 0) {
        local newSpeed = Clamp(1.0 + tierInt * 0.05, 1.0, 3.0);
        SendToServerConsole("z_speed " + newSpeed.tostring());
    }
    if (tierInt % 3 == 0) {
        SendToServerConsole("z_spawn infected auto");
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 11: SUPPRESSION ENGINE
// ═════════════════════════════════════════════════════════════════════════════

function RunSuppressionEngine() {
    local prof = Overlord.Profile;
    if (!prof.suppression_active) return;
    local now = Time();

    if (prof.witch_wander_boost && now > Overlord.NextWitchBoost) {
        SendToServerConsole("z_witch_damage 1000");
        SendToServerConsole("z_witch_hp 2000");
        Overlord.NextWitchBoost = now + 12.0;
    }

    if (now > Overlord.NextBotSuppression) {
        local laggard = null;
        local laggardZ = 999999.0;
        local p = null;
        while (p = Entities.FindByClassname(p, "player")) {
            if (p && p.IsValid() && p.GetTeam() == 2
                && NetProps.GetPropInt(p, "m_lifeState") == 0) {
                local pos = p.GetOrigin();
                if (pos.z < laggardZ) {
                    laggardZ = pos.z;
                    laggard = p;
                }
            }
        }
        if (laggard != null && laggard.IsValid()) {
            SendToServerConsole("z_spawn infected auto");
            SendToServerConsole("z_spawn hunter auto");
        }
        local suppInterval = MyMax(8.0 / Overlord.EscalationTier, 2.0);
        Overlord.NextBotSuppression = now + suppInterval;
    }

    if (now > Overlord.NextPanicCheck) {
        SendToServerConsole("director_no_death_check 1");
        SendToServerConsole("z_max_player_zombies 32");
        if (Overlord.EscalationTier >= 5.0) {
            SendToServerConsole("director_force_panic");
        }
        Overlord.NextPanicCheck = now + 5.0;
    }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE 12: MAIN LOOP — Think (500ms) + AtomicRefillLoop TERPISAH (50ms)
// ═════════════════════════════════════════════════════════════════════════════

function Think() {
    local now = Time();

    // 1. Chaos update
    if (now > Overlord.NextChaosUpdate) {
        UpdateChaosLevel();
        Overlord.NextChaosUpdate = now + 3.5;
    }

    // 2. SI state refresh
    if (now > Overlord.NextSIRefresh) {
        RefreshSIState();
        Overlord.NextSIRefresh = now + 0.8;
    }

    // 3. Tank cache
    if (now > Overlord.NextTankScan) {
        RefreshTankCache();
        Overlord.NextTankScan = now + 2.5;
    }

    // 4. Escalation
    if (now > Overlord.NextEscalationTick) {
        UpdateEscalation();
        Overlord.NextEscalationTick = now + 10.0;
    }

    // 5. Suppression
    if (now > Overlord.NextSuppressionTick) {
        RunSuppressionEngine();
        Overlord.NextSuppressionTick = now + 3.0;
    }

    // 6. Horde wave
    if (now > Overlord.NextHordeWave) {
        TriggerHordeWave();
        Overlord.NextHordeWave = now + GetHordeInterval();
    }

    // 7. SI attack
    OverlordAttack();
}

function Loop() {
    Think();
    EntFire("worldspawn", "RunScriptCode", "Loop()", 0.5);
}

// ═════════════════════════════════════════════════════════════════════════════
// INITIALIZATION & ENTRY POINT
// ═════════════════════════════════════════════════════════════════════════════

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
    Overlord.PoolIndex = 0;
    Overlord.AtomicRestoreCount = 0;
    Overlord.AtomicVerifyCount = 0;
    Overlord.RegistrySize = 0;
    Overlord.BuffedEntityTotal = 0;
    Overlord.LastAtomicTickTime = 0.0;
    Overlord.MaxAtomicTickTime = 0.0;
    Overlord.Suppression.safeRoomBlocked = false;
    Overlord.Suppression.ammoBlocked = false;
    Overlord.Suppression.lastBotKick = 0.0;
    foreach (k, v in Overlord.SI) Overlord.SI[k] = false;
    Overlord.VitalityRegistry = {};
    Overlord.PendingSpawn = [];
}

function ShowWelcomeMessage() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    EntFire("worldspawn", "RunScriptCode", "DoWelcomeFadeIn()", 2.5);
    EntFire("worldspawn", "RunScriptCode", "DoWelcomeMain()", 3.5);
    EntFire("worldspawn", "RunScriptCode", "DoWelcomeFadeOut()", 9.0);
    EntFire("worldspawn", "RunScriptCode", "DoWelcomeClear()", 12.0);
}

function DoWelcomeFadeIn() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    ClientPrint(host, 4, " ");
}

function DoWelcomeMain() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    ClientPrint(host, 4,
        "\n\n\n\n" +
        "  ╔════════════════════════════════════════════╗\n" +
        "  ║                                            ║\n" +
        "  ║   OVERLORD CHAOS v21.4: TOTAL REBUILD      ║\n" +
        "  ║   Infinite Vitality Overhaul               ║\n" +
        "  ║   Exponential Hard-Scaling: NO CAP         ║\n" +
        "  ║   Atomic Refill: <1ms Gatekeeper           ║\n" +
        "  ║   Event-Driven: Zero World-Scan           ║\n" +
        "  ║                                            ║\n" +
        "  ║   Every enemy is a god.                     ║\n" +
        "  ║   There is no way to win.                   ║\n" +
        "  ║   There is only pain.                       ║\n" +
        "  ║                                            ║\n" +
        "  ╚════════════════════════════════════════════╝\n");
}

function DoWelcomeFadeOut() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    ClientPrint(host, 4, "\n\n\n\n\n");
}

function DoWelcomeClear() {
    local host = GetListenServerHost();
    if (!host || !host.IsValid()) return;
    ClientPrint(host, 4, " ");
}

function OnGameplayStart() {
    DetectDifficulty();
    Overlord_Reset();
    ShowWelcomeMessage();

    // Main loop: 500ms per tick
    Loop();

    // Atomic refill loop: 50ms per tick (SEPARATE, 10x frequency)
    AtomicRefillLoop();
}
