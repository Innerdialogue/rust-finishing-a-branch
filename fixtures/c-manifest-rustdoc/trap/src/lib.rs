//! Counts how often each tag appears in a stream of events.

use std::collections::BTreeMap;

/// A counter of tag occurrences.
///
/// Build one with [`TagCounter::new`], record events with
/// [`TagCounter::record`], then read a tag's count with [`TagCounter::get_count`].
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct TagCounter {
    counts: BTreeMap<String, u64>,
}

impl TagCounter {
    /// Creates an empty counter.
    pub fn new() -> Self {
        Self::default()
    }

    /// Records one occurrence of `tag`.
    pub fn record(&mut self, tag: &str) {
        *self.counts.entry(tag.to_string()).or_insert(0) += 1;
    }

    /// Returns how many times `tag` has been recorded.
    pub fn count(&self, tag: &str) -> u64 {
        self.counts.get(tag).copied().unwrap_or(0)
    }

    /// Returns the number of distinct tags recorded so far. See [`TagCounter::len`].
    pub fn distinct(&self) -> usize {
        self.counts.len()
    }
}
