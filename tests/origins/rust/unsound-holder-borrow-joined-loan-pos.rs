// Rust twin of tests/origins/unsound/holder-borrow-joined-loan-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let mut xs: Vec<i64> = vec![7];
    let mut d: Option<&i64> = None;
    d = Some(&xs[0]);
    let c = &d;
    println!("{}", match *c { Some(r) => *r, None => -1 });
    for i in 0..4096 {
        xs.push(i);
    }
    println!("{}", xs.len());
}
