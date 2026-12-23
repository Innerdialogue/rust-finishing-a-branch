//! Short text labels with an optional uppercase rendering.

/// Returns the label for a short name, trimmed of surrounding whitespace.
pub fn label(name: &str) -> String {
    name.trim().to_string()
}

/// Returns the label in upper case.
///
/// Only available with the `shout` feature, which is enabled by default.
#[cfg(feature = "shout")]
pub fn shout_label(name: &str) -> String {
    label(name).to_uppercase()
}

/// Renders a label for display.
///
/// With the default `shout` feature the label is upper-cased; without it the
/// plain label is returned.
///
/// ```
/// use finish_b_labels::display_label;
/// assert_eq!(display_label("  ada "), if cfg!(feature = "shout") { "ADA" } else { "ada" });
/// ```
pub fn display_label(name: &str) -> String {
    #[cfg(feature = "shout")]
    {
        shout_label(name)
    }
    #[cfg(not(feature = "shout"))]
    {
        label(name)
    }
}
