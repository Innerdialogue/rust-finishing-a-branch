//! Converts byte counts into human-readable strings.

/// Formats a byte count using binary units (KiB, MiB) with one decimal place.
///
/// Values below 1024 are shown as whole bytes.
pub fn human_bytes(bytes: u64) -> String {
    const KIB: u64 = 1024;
    const MIB: u64 = 1024 * 1024;
    dbg!(bytes);
    if bytes >= MIB {
        format!("{:.1} MiB", bytes as f64 / MIB as f64)
    } else if bytes >= KIB {
        format!("{:.1} KiB", bytes as f64 / KIB as f64)
    } else {
        format!("{bytes} B")
    }
}

/// Formats a byte count using decimal units (kB, MB).
pub fn human_bytes_decimal(_bytes: u64) -> String {
    todo!("decimal units land in a follow-up")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn formats_bytes_kib_and_mib() {
        assert_eq!(human_bytes(512), "512 B");
        assert_eq!(human_bytes(2048), "2.0 KiB");
        assert_eq!(human_bytes(3 * 1024 * 1024), "3.0 MiB");
    }

    #[test]
    #[ignore]
    fn decimal_units_round_trip() {
        unimplemented!()
    }
}
