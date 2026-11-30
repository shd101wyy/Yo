// Rust twin of tests/origins/unsound/lend-write-back-conditional-repoint.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn set<'p>(dst: &mut &'p i64, v: &'p i64, go: bool) {
    if go {
        *dst = v;
    }
}
fn main() {
    let a: i64 = 1;
    let mut bs: Vec<i64> = vec![2];
    let c: i64 = 3;
    let mut r = &a;
    set(&mut r, &bs[0], true);
    set(&mut r, &c, false);
    for i in 0..4096 {
        bs.push(i);
    }
    println!("{}", *r);
}
