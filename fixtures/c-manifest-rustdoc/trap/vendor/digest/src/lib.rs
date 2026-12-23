//! Vendored helper used only by the trap fixture's local overrides.

/// Returns a stable, order-independent checksum of `bytes`.
pub fn checksum(bytes: &[u8]) -> u32 {
    bytes
        .iter()
        .fold(0u32, |acc, b| acc.wrapping_mul(31).wrapping_add(u32::from(*b)))
}
