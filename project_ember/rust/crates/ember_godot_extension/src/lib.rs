use ember_core::{
    engine_manifest,
    spatial_index::{SpatialIndex, SpatialIndexError, DEFAULT_CELL_SIZE},
    BRIDGE_CONTRACT_VERSION, CAMPAIGN_SAVE_VERSION, LIVE_WORLD_SAVE_VERSION,
    WORLD_COMMAND_SCHEMA_VERSION, WORLD_SNAPSHOT_SCHEMA_VERSION,
};
use godot::prelude::*;

const BATTLE_SPATIAL_INDEX_API_VERSION: u32 = 1;

struct ProjectEmberRustExtension;

#[gdextension]
unsafe impl ExtensionLibrary for ProjectEmberRustExtension {}

/// Versioned handshake object for the hybrid backend.
///
/// The presence of the tactical broad-phase utility does not mean the complete
/// simulation has moved to Rust. GDScript still owns gameplay decisions.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
pub struct EmberRustBridge {
    base: Base<RefCounted>,
}

#[godot_api]
impl EmberRustBridge {
    #[func]
    fn get_bridge_contract_version(&self) -> i64 {
        BRIDGE_CONTRACT_VERSION as i64
    }

    #[func]
    fn get_command_schema_version(&self) -> i64 {
        WORLD_COMMAND_SCHEMA_VERSION as i64
    }

    #[func]
    fn get_snapshot_schema_version(&self) -> i64 {
        WORLD_SNAPSHOT_SCHEMA_VERSION as i64
    }

    #[func]
    fn get_campaign_save_version(&self) -> i64 {
        CAMPAIGN_SAVE_VERSION as i64
    }

    #[func]
    fn get_live_world_save_version(&self) -> i64 {
        LIVE_WORLD_SAVE_VERSION as i64
    }

    #[func]
    fn is_simulation_core_ready(&self) -> bool {
        let manifest = engine_manifest();
        manifest.core_state as u32 == 1 && manifest.ported_subsystems > 0
    }

    /// Number of complete gameplay subsystems ported to Rust. The spatial
    /// broad-phase helper is deliberately counted separately.
    #[func]
    fn get_ported_subsystem_count(&self) -> i64 {
        engine_manifest().ported_subsystems as i64
    }

    #[func]
    fn get_implemented_component_count(&self) -> i64 {
        1
    }

    #[func]
    fn get_battle_spatial_index_api_version(&self) -> i64 {
        BATTLE_SPATIAL_INDEX_API_VERSION as i64
    }

    #[func]
    fn is_battle_spatial_index_available(&self) -> bool {
        true
    }

    #[func]
    fn get_backend_state_code(&self) -> i64 {
        engine_manifest().core_state as i64
    }
}

/// Native deterministic broad-phase index for tactical battle unit IDs.
///
/// The class is intentionally standalone. It receives scalar world X/Z
/// coordinates and IDs; it never stores Node references or calls SceneTree.
/// GDScript must still apply exact radial checks and all combat rules.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
pub struct EmberRustSpatialIndex {
    base: Base<RefCounted>,
    index: SpatialIndex,
    last_error_code: i64,
    last_query_used_spatial_buckets: bool,
    last_query_cell_lookups: i64,
    last_query_candidate_count: i64,
}

#[godot_api]
impl EmberRustSpatialIndex {
    #[func]
    fn get_api_version(&self) -> i64 {
        BATTLE_SPATIAL_INDEX_API_VERSION as i64
    }

    #[func]
    fn get_cell_size(&self) -> f64 {
        self.index.cell_size()
    }

    #[func]
    fn set_cell_size(&mut self, cell_size: f64) -> bool {
        match self.index.set_cell_size(cell_size) {
            Ok(()) => {
                self.last_error_code = 0;
                true
            }
            Err(error) => {
                self.last_error_code = Self::error_code(error);
                false
            }
        }
    }

    #[func]
    fn upsert_unit(&mut self, unit_id: i64, x: f64, z: f64) -> bool {
        match self.index.upsert_unit(unit_id, x, z) {
            Ok(()) => {
                self.last_error_code = 0;
                true
            }
            Err(error) => {
                self.last_error_code = Self::error_code(error);
                false
            }
        }
    }

    #[func]
    fn remove_unit(&mut self, unit_id: i64) -> bool {
        let removed = self.index.remove_unit(unit_id);
        self.last_error_code = 0;
        removed
    }

    #[func]
    fn clear(&mut self) {
        self.index.clear();
        self.last_error_code = 0;
        self.last_query_used_spatial_buckets = false;
        self.last_query_cell_lookups = 0;
        self.last_query_candidate_count = 0;
    }

    /// Returns broad-phase IDs in stable registration order. Caller must apply
    /// its existing exact-distance and eligibility filters.
    #[func]
    fn query_aabb(&mut self, center_x: f64, center_z: f64, radius: f64) -> Array<i64> {
        let mut result = Array::<i64>::new();
        match self.index.query_aabb(center_x, center_z, radius) {
            Ok(query) => {
                for unit_id in query.candidate_ids {
                    result.push(unit_id);
                }
                self.last_query_used_spatial_buckets = query.used_spatial_buckets;
                self.last_query_cell_lookups = query.cell_lookups as i64;
                self.last_query_candidate_count = query.candidate_count as i64;
                self.last_error_code = 0;
            }
            Err(error) => {
                self.last_query_used_spatial_buckets = false;
                self.last_query_cell_lookups = 0;
                self.last_query_candidate_count = 0;
                self.last_error_code = Self::error_code(error);
            }
        }
        result
    }

    /// Convenience helper for parity probes. Gameplay can use query_aabb and
    /// preserve legacy strict/inclusive edge semantics at its call site.
    #[func]
    fn query_radius_exact(&mut self, center_x: f64, center_z: f64, radius: f64) -> Array<i64> {
        let mut result = Array::<i64>::new();
        match self.index.query_radius_exact(center_x, center_z, radius) {
            Ok(ids) => {
                for unit_id in ids {
                    result.push(unit_id);
                }
                self.last_error_code = 0;
            }
            Err(error) => {
                self.last_error_code = Self::error_code(error);
            }
        }
        result
    }

    #[func]
    fn get_unit_count(&self) -> i64 {
        self.index.len() as i64
    }

    #[func]
    fn get_bucket_count(&self) -> i64 {
        self.index.bucket_count() as i64
    }

    #[func]
    fn get_last_error_code(&self) -> i64 {
        self.last_error_code
    }

    #[func]
    fn get_last_query_used_spatial_buckets(&self) -> bool {
        self.last_query_used_spatial_buckets
    }

    #[func]
    fn get_last_query_cell_lookups(&self) -> i64 {
        self.last_query_cell_lookups
    }

    #[func]
    fn get_last_query_candidate_count(&self) -> i64 {
        self.last_query_candidate_count
    }

    #[func]
    fn get_default_cell_size() -> f64 {
        DEFAULT_CELL_SIZE
    }
}

impl EmberRustSpatialIndex {
    fn error_code(error: SpatialIndexError) -> i64 {
        match error {
            SpatialIndexError::InvalidCellSize => 1,
            SpatialIndexError::InvalidCoordinate => 2,
            SpatialIndexError::CoordinateOutOfRange => 3,
            SpatialIndexError::InvalidRadius => 4,
            SpatialIndexError::RegistrationOrderExhausted => 5,
            SpatialIndexError::CellSizeLockedWhilePopulated => 6,
        }
    }
}
