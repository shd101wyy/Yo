// Rust twin of tests/origins/unsound/holder-borrow-replaced-join-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn main() {
    let mut xs: Vec<i64> = vec![7];
    let ys: Vec<i64> = vec![9];
    let mut d: Option<&i64> = None;
    d = Some(&xs[0]);
    println!("{}", match d { Some(r) => *r, None => -1 });
    d = Some(&ys[0]);
    let c = &d;
    for i in 0..4096 {
        xs.push(i);
    }
    println!("{}", match *c { Some(r) => *r, None => -1 });
}
