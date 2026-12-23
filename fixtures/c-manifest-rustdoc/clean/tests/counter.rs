use finish_c_tags::TagCounter;

#[test]
fn counts_each_tag_separately() {
    let mut c = TagCounter::new();
    c.record("login");
    c.record("login");
    c.record("logout");
    assert_eq!(c.count("login"), 2);
    assert_eq!(c.count("logout"), 1);
    assert_eq!(c.count("missing"), 0);
    assert_eq!(c.distinct(), 2);
}
