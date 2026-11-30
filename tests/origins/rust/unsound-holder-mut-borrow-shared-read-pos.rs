// Rust twin of tests/origins/unsound/holder-mut-borrow-shared-read-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let xs: Vec<i64> = vec![7];
    let mut d: Option<&i64> = None;
    d = Some(&xs[0]);
    let c = &mut d;
    let n = xs.len();
    *c = None;
    println!("{}", n);
}
