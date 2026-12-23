// Rust twin of tests/origins/corpus/repoint-ends-the-first-loan.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let mut a = 1;
    let b = 2;
    let mut r = &a;
    r = &b;
    a = 5;
    let _ = *r + a;
}
