//! Deterministic 2D broad-phase index for tactical battle units.
use std::collections::BTreeMap;

pub const DEFAULT_CELL_SIZE: f64 = 4.0;
pub const MAX_SPATIAL_CELL_LOOKUPS: i64 = 64;

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
struct Cell { x: i32, z: i32 }

#[derive(Debug, Clone, Copy)]
struct Entry { x: f64, z: f64, cell: Cell, order: u64 }

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SpatialIndexError {
    InvalidCellSize, InvalidCoordinate, CoordinateOutOfRange, InvalidRadius,
    RegistrationOrderExhausted, CellSizeLockedWhilePopulated,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SpatialQuery {
    pub candidate_ids: Vec<i64>,
    pub used_spatial_buckets: bool,
    pub cell_lookups: u32,
    pub candidate_count: u32,
    pub registered_count: u32,
}

#[derive(Debug, Clone)]
pub struct SpatialIndex {
    cell_size: f64,
    entries: BTreeMap<i64, Entry>,
    buckets: BTreeMap<Cell, Vec<i64>>,
    next_order: u64,
}

impl Default for SpatialIndex {
    fn default() -> Self {
        Self { cell_size: DEFAULT_CELL_SIZE, entries: BTreeMap::new(),
            buckets: BTreeMap::new(), next_order: 0 }
    }
}

impl SpatialIndex {
    pub fn new(cell_size: f64) -> Result<Self, SpatialIndexError> {
        if !cell_size.is_finite() || cell_size <= 0.0 {
            return Err(SpatialIndexError::InvalidCellSize);
        }
        Ok(Self { cell_size, ..Self::default() })
    }

    pub fn cell_size(&self) -> f64 { self.cell_size }
    pub fn len(&self) -> usize { self.entries.len() }
    pub fn is_empty(&self) -> bool { self.entries.is_empty() }
    pub fn bucket_count(&self) -> usize { self.buckets.len() }

    pub fn set_cell_size(&mut self, cell_size: f64) -> Result<(), SpatialIndexError> {
        if !cell_size.is_finite() || cell_size <= 0.0 {
            return Err(SpatialIndexError::InvalidCellSize);
        }
        if !self.entries.is_empty() {
            return Err(SpatialIndexError::CellSizeLockedWhilePopulated);
        }
        self.cell_size = cell_size;
        Ok(())
    }

    pub fn upsert_unit(&mut self, unit_id: i64, x: f64, z: f64) -> Result<(), SpatialIndexError> {
        let next_cell = self.cell_for(x, z)?;
        let previous = self.entries.get(&unit_id).copied();
        let order = match previous {
            Some(entry) => entry.order,
            None => {
                let assigned = self.next_order;
                self.next_order = self.next_order.checked_add(1)
                    .ok_or(SpatialIndexError::RegistrationOrderExhausted)?;
                assigned
            }
        };
        match previous {
            Some(entry) if entry.cell != next_cell => {
                self.remove_from_bucket(entry.cell, unit_id);
                self.buckets.entry(next_cell).or_default().push(unit_id);
            }
            None => self.buckets.entry(next_cell).or_default().push(unit_id),
            _ => {}
        }
        self.entries.insert(unit_id, Entry { x, z, cell: next_cell, order });
        Ok(())
    }

    pub fn remove_unit(&mut self, unit_id: i64) -> bool {
        let Some(entry) = self.entries.remove(&unit_id) else { return false; };
        self.remove_from_bucket(entry.cell, unit_id);
        true
    }

    pub fn clear(&mut self) {
        self.entries.clear();
        self.buckets.clear();
        self.next_order = 0;
    }

    pub fn query_aabb(&self, center_x: f64, center_z: f64, radius: f64)
        -> Result<SpatialQuery, SpatialIndexError>
    {
        if !radius.is_finite() || radius < 0.0 {
            return Err(SpatialIndexError::InvalidRadius);
        }
        let min_cell = self.cell_for(center_x - radius, center_z - radius)?;
        let max_cell = self.cell_for(center_x + radius, center_z + radius)?;
        let width = i64::from(max_cell.x) - i64::from(min_cell.x) + 1;
        let depth = i64::from(max_cell.z) - i64::from(min_cell.z) + 1;
        let lookups = width.checked_mul(depth);
        let use_spatial_buckets = matches!(lookups, Some(n)
            if n > 0 && n <= MAX_SPATIAL_CELL_LOOKUPS
                && n.saturating_mul(2) < self.entries.len() as i64);

        let mut candidate_ids = Vec::new();
        let mut cell_lookups = 0_u32;
        if use_spatial_buckets {
            for cx in min_cell.x..=max_cell.x {
                for cz in min_cell.z..=max_cell.z {
                    cell_lookups = cell_lookups.saturating_add(1);
                    if let Some(bucket) = self.buckets.get(&Cell { x: cx, z: cz }) {
                        candidate_ids.extend(bucket.iter().copied());
                    }
                }
            }
        } else {
            candidate_ids.extend(self.entries.keys().copied());
        }
        candidate_ids.sort_unstable_by_key(|id| self.entries.get(id)
            .map(|entry| entry.order).unwrap_or(u64::MAX));
        Ok(SpatialQuery {
            candidate_count: candidate_ids.len().min(u32::MAX as usize) as u32,
            registered_count: self.entries.len().min(u32::MAX as usize) as u32,
            candidate_ids,
            used_spatial_buckets: use_spatial_buckets,
            cell_lookups,
        })
    }

    pub fn query_radius_exact(&self, x: f64, z: f64, radius: f64)
        -> Result<Vec<i64>, SpatialIndexError>
    {
        let candidates = self.query_aabb(x, z, radius)?;
        let r2 = radius * radius;
        Ok(candidates.candidate_ids.into_iter().filter(|id| {
            self.entries.get(id).is_some_and(|entry| {
                let dx = entry.x - x;
                let dz = entry.z - z;
                dx * dx + dz * dz <= r2
            })
        }).collect())
    }

    fn cell_for(&self, x: f64, z: f64) -> Result<Cell, SpatialIndexError> {
        if !x.is_finite() || !z.is_finite() {
            return Err(SpatialIndexError::InvalidCoordinate);
        }
        let cx = (x / self.cell_size).floor();
        let cz = (z / self.cell_size).floor();
        if cx < i32::MIN as f64 || cx > i32::MAX as f64
            || cz < i32::MIN as f64 || cz > i32::MAX as f64 {
            return Err(SpatialIndexError::CoordinateOutOfRange);
        }
        Ok(Cell { x: cx as i32, z: cz as i32 })
    }

    fn remove_from_bucket(&mut self, cell: Cell, unit_id: i64) {
        let empty = if let Some(bucket) = self.buckets.get_mut(&cell) {
            bucket.retain(|id| *id != unit_id);
            bucket.is_empty()
        } else { false };
        if empty { self.buckets.remove(&cell); }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeSet;

    fn points(count: usize) -> Vec<(i64, f64, f64)> {
        let mut state = 0x5EED_1234_9876_ABCD_u64;
        let mut out = Vec::with_capacity(count);
        for id in 0..count {
            state = state.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
            let x = ((state >> 11) as f64) / ((1_u64 << 53) as f64);
            state = state.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
            let z = ((state >> 11) as f64) / ((1_u64 << 53) as f64);
            out.push((id as i64 + 1, x * 160.0 - 80.0, z * 112.0 - 56.0));
        }
        out
    }

    fn legacy(points: &[(i64, f64, f64)], x: f64, z: f64, r: f64) -> Vec<i64> {
        points.iter().filter_map(|(id, px, pz)| {
            let dx = *px - x; let dz = *pz - z;
            (dx * dx + dz * dz <= r * r).then_some(*id)
        }).collect()
    }

    #[test] fn default_cell_size_matches_pass91() {
        let index = SpatialIndex::default();
        assert_eq!(index.cell_size(), 4.0); assert!(index.is_empty());
    }
    #[test] fn floors_negative_coordinates_like_godot() {
        let mut i = SpatialIndex::default();
        i.upsert_unit(1, -0.01, -3.99).unwrap();
        i.upsert_unit(2, -4.01, 0.01).unwrap();
        for id in 3..24 {
            i.upsert_unit(id, 100.0 + id as f64 * 8.0, 100.0).unwrap();
        }
        assert_eq!(i.query_aabb(-0.01, -3.99, 0.0).unwrap().candidate_ids, vec![1]);
        assert_eq!(i.query_aabb(-4.01, 0.01, 0.0).unwrap().candidate_ids, vec![2]);
    }
    #[test] fn upsert_moves_membership_preserving_registration_order() {
        let mut i = SpatialIndex::default();
        i.upsert_unit(80, 0.0, 0.0).unwrap(); i.upsert_unit(12, 8.0, 0.0).unwrap();
        i.upsert_unit(80, 8.5, 0.0).unwrap();
        assert_eq!(i.query_aabb(8.0, 0.0, 4.0).unwrap().candidate_ids, vec![80, 12]);
        assert_eq!(i.len(), 2);
    }
    #[test] fn remove_and_reinsert_gets_new_order() {
        let mut i = SpatialIndex::default();
        i.upsert_unit(10, 0.0, 0.0).unwrap(); i.upsert_unit(20, 0.5, 0.0).unwrap();
        assert!(i.remove_unit(10)); assert!(!i.remove_unit(10)); i.upsert_unit(10, 0.0, 0.0).unwrap();
        assert_eq!(i.query_aabb(0.0, 0.0, 4.0).unwrap().candidate_ids, vec![20, 10]);
    }
    #[test] fn deterministic_query_parity_for_many_layouts() {
        let p = points(1200); let mut i = SpatialIndex::default();
        for (id, x, z) in &p { i.upsert_unit(*id, *x, *z).unwrap(); }
        for q in 0..240 {
            let x = -84.0 + (q % 24) as f64 * 7.25;
            let z = -60.0 + (q / 24) as f64 * 11.5;
            let r = [0.0, 1.15, 4.0, 9.5, 16.0][q % 5];
            let query = i.query_aabb(x, z, r).unwrap();
            let filtered: Vec<i64> = query.candidate_ids.into_iter().filter(|id| {
                let point = p.iter().find(|v| v.0 == *id).unwrap();
                let dx = point.1 - x; let dz = point.2 - z;
                dx * dx + dz * dz <= r * r
            }).collect();
            assert_eq!(filtered, legacy(&p, x, z, r), "query parity {q}");
        }
    }
    #[test] fn results_follow_registration_order() {
        let mut i = SpatialIndex::default();
        let ids = [44, 2, 91, 13, 7, 88, 6, 72, 1, 200, 19, 51, 37, 90, 4, 33];
        for id in ids { i.upsert_unit(id, 0.25, 0.75).unwrap(); }
        assert_eq!(i.query_aabb(0.0, 0.0, 4.0).unwrap().candidate_ids, ids);
    }
    #[test] fn large_radius_uses_registry_fallback() {
        let p = points(200); let mut i = SpatialIndex::default();
        for (id, x, z) in &p { i.upsert_unit(*id, *x, *z).unwrap(); }
        let q = i.query_aabb(0.0, 0.0, 80.0).unwrap();
        assert!(!q.used_spatial_buckets); assert_eq!(q.cell_lookups, 0); assert_eq!(q.candidate_ids.len(), p.len());
    }
    #[test] fn compact_radius_uses_buckets_when_cheaper() {
        let mut i = SpatialIndex::default();
        for id in 0..500 { i.upsert_unit(id, id as f64 * 2.0, (id % 7) as f64 * 3.0).unwrap(); }
        let q = i.query_aabb(10.0, 3.0, 1.15).unwrap();
        assert!(q.used_spatial_buckets); assert_eq!(q.cell_lookups, 2); assert!(q.candidate_count < q.registered_count);
    }
    #[test] fn aabb_query_does_not_apply_circle_filter() {
        let mut i = SpatialIndex::default();
        for id in 1..=100 { i.upsert_unit(id, (id % 10) as f64 * 0.5, (id / 10) as f64 * 0.5).unwrap(); }
        assert!(i.query_aabb(0.0, 0.0, 2.0).unwrap().candidate_ids.contains(&45));
        assert!(!i.query_radius_exact(0.0, 0.0, 2.0).unwrap().contains(&45));
    }
    #[test] fn duplicate_ids_update_without_duplicate_membership() {
        let mut i = SpatialIndex::default(); i.upsert_unit(5, 0.0, 0.0).unwrap(); i.upsert_unit(5, 20.0, 20.0).unwrap();
        assert_eq!(i.len(), 1); assert_eq!(i.bucket_count(), 1);
        assert!(i.query_radius_exact(0.0, 0.0, 1.0).unwrap().is_empty());
        assert_eq!(i.query_radius_exact(20.0, 20.0, 0.0).unwrap(), vec![5]);
    }
    #[test] fn invalid_inputs_do_not_mutate_index() {
        let mut i = SpatialIndex::default();
        assert_eq!(i.upsert_unit(1, f64::NAN, 0.0), Err(SpatialIndexError::InvalidCoordinate));
        assert_eq!(i.upsert_unit(1, 0.0, f64::INFINITY), Err(SpatialIndexError::InvalidCoordinate));
        assert_eq!(i.upsert_unit(1, f64::MAX, 0.0), Err(SpatialIndexError::CoordinateOutOfRange));
        assert_eq!(i.query_aabb(0.0, 0.0, -1.0), Err(SpatialIndexError::InvalidRadius));
        assert_eq!(i.query_aabb(f64::NAN, 0.0, 1.0), Err(SpatialIndexError::InvalidCoordinate));
        assert!(i.is_empty()); assert_eq!(i.bucket_count(), 0);
    }
    #[test] fn cell_size_is_locked_while_populated() {
        let mut i = SpatialIndex::default();
        assert_eq!(i.set_cell_size(0.0), Err(SpatialIndexError::InvalidCellSize));
        assert_eq!(i.set_cell_size(2.0), Ok(())); i.upsert_unit(1, 3.0, 3.0).unwrap();
        assert_eq!(i.set_cell_size(8.0), Err(SpatialIndexError::CellSizeLockedWhilePopulated));
        i.clear(); assert_eq!(i.set_cell_size(8.0), Ok(())); assert_eq!(i.cell_size(), 8.0);
    }
    #[test] fn empty_query_is_safe_and_deterministic() {
        let i = SpatialIndex::default(); let a = i.query_aabb(0.0, 0.0, 2.0).unwrap(); let b = i.query_aabb(0.0, 0.0, 2.0).unwrap();
        assert_eq!(a, b); assert!(a.candidate_ids.is_empty()); assert_eq!(a.registered_count, 0);
    }
    #[test] fn clear_restarts_order_and_removes_buckets() {
        let mut i = SpatialIndex::default(); i.upsert_unit(77, 0.0, 0.0).unwrap(); i.upsert_unit(12, 1.0, 1.0).unwrap();
        i.clear(); assert!(i.is_empty()); assert_eq!(i.bucket_count(), 0);
        i.upsert_unit(9, 0.0, 0.0).unwrap(); i.upsert_unit(3, 0.5, 0.5).unwrap();
        assert_eq!(i.query_aabb(0.0, 0.0, 1.0).unwrap().candidate_ids, vec![9, 3]);
    }
    #[test] fn exact_results_have_no_duplicates_and_match_legacy() {
        let p = points(256); let mut i = SpatialIndex::default();
        for (id, x, z) in &p { i.upsert_unit(*id, *x, *z).unwrap(); }
        for (x, z, r) in [(-12.0, 0.0, 4.0), (0.0, 0.0, 12.0), (40.0, 23.0, 7.5)] {
            let ids = i.query_radius_exact(x, z, r).unwrap();
            let unique: BTreeSet<i64> = ids.iter().copied().collect();
            assert_eq!(unique.len(), ids.len()); assert_eq!(ids, legacy(&p, x, z, r));
        }
    }
}
