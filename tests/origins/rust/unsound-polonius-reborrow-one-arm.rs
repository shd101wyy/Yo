// Rust twin of tests/origins/unsound/polonius-reborrow-one-arm.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn pick(c: bool, a: &mut i32) -> &mut i32 {
    let b = &mut *a;
    if c {
        b
    } else {
        a
    }
}
fn main() {
    let mut x = 1;
    *pick(true, &mut x) = 2;
    let p = pick(false, &mut x);
    *p += 3;
    assert!(x == 5);
}
