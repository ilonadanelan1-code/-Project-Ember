//! Portable contracts and deterministic simulation primitives shared by the
//! Project Ember Rust core and the Godot GDExtension bridge.
//!
//! Stage 2 ports the tactical battle broad-phase spatial index. It returns
//! candidate IDs only; GDScript remains authoritative for exact combat rules
//! until parity gates are run with a compiled native extension.

pub mod spatial_index;

/// Version of the public Godot <-> Rust bridge contract.
pub const BRIDGE_CONTRACT_VERSION: u32 = 2;

/// Version of the future command envelope exchanged across the bridge.
pub const WORLD_COMMAND_SCHEMA_VERSION: u32 = 1;

/// Version of the future world snapshot exchanged across the bridge.
pub const WORLD_SNAPSHOT_SCHEMA_VERSION: u32 = 1;

/// Existing Project Ember save formats remain unchanged during integration.
pub const CAMPAIGN_SAVE_VERSION: u32 = 1;
pub const LIVE_WORLD_SAVE_VERSION: u32 = 1;

/// Explicit state prevents an unported scaffold from being mistaken for a game core.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u32)]
pub enum CoreState {
    BridgeScaffoldOnly = 0,
    SimulationReady = 1,
}

/// High-level subsystem identifiers reserved for staged migration.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SimulationSubsystem {
    TacticalBattleSpatialIndex,
    WorldSimulation,
    KingdomAi,
    Economy,
    Diplomacy,
    LiveWorldEvents,
    TacticalBattle,
    SaveLoad,
}

/// Immutable integration manifest; safe to expose to Godot without passing game state.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EngineManifest {
    pub bridge_contract_version: u32,
    pub command_schema_version: u32,
    pub snapshot_schema_version: u32,
    pub campaign_save_version: u32,
    pub live_world_save_version: u32,
    pub core_state: CoreState,
    pub ported_subsystems: u32,
}

/// Returns the manifest for this scaffold build.
pub const fn engine_manifest() -> EngineManifest {
    EngineManifest {
        bridge_contract_version: BRIDGE_CONTRACT_VERSION,
        command_schema_version: WORLD_COMMAND_SCHEMA_VERSION,
        snapshot_schema_version: WORLD_SNAPSHOT_SCHEMA_VERSION,
        campaign_save_version: CAMPAIGN_SAVE_VERSION,
        live_world_save_version: LIVE_WORLD_SAVE_VERSION,
        core_state: CoreState::BridgeScaffoldOnly,
        ported_subsystems: 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn save_versions_match_current_godot_project() {
        let manifest = engine_manifest();
        assert_eq!(manifest.campaign_save_version, 1);
        assert_eq!(manifest.live_world_save_version, 1);
    }

    #[test]
    fn scaffold_does_not_claim_ported_gameplay() {
        let manifest = engine_manifest();
        assert_eq!(manifest.core_state, CoreState::BridgeScaffoldOnly);
        assert_eq!(manifest.ported_subsystems, 0);
    }

    #[test]
    fn bridge_contract_is_versioned() {
        let manifest = engine_manifest();
        assert_eq!(manifest.bridge_contract_version, 2);
        assert_eq!(manifest.command_schema_version, 1);
        assert_eq!(manifest.snapshot_schema_version, 1);
    }
}
