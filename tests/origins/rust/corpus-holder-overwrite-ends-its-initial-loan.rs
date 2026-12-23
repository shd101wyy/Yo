// Rust twin of tests/origins/corpus/holder-overwrite-ends-its-initial-loan.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let mut a = 1;
    let b = 2;
    let mut h = Some(&a);
    h = Some(&b);
    a = 5;
    let _ = match h {
        Some(r) => *r + a,
        None => a,
    };
}
