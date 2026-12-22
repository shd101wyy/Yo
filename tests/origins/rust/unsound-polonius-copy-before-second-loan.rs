// Rust twin of tests/origins/unsound/polonius-copy-before-second-loan.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let x = 1;
    let mut y = 2;
    let mut p = &x;
    let q = p;
    p = &y;
    let k = *p;
    y = 3;
    assert!(*q + y + k == 6);
}
