use finish_b_labels::{display_label, label};

#[test]
fn label_trims_whitespace() {
    assert_eq!(label("  ada "), "ada");
}

#[test]
fn display_label_follows_feature() {
    let expected = if cfg!(feature = "shout") {
        "ADA"
    } else {
        "ada"
    };
    assert_eq!(display_label("  ada "), expected);
}
