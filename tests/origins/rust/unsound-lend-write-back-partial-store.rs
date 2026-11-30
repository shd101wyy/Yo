// Rust twin of tests/origins/unsound/lend-write-back-partial-store.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn put_b<'p>(dst: &mut (Option<&'p i64>, Option<&'p i64>), v: &'p i64) {
    dst.1 = Some(v);
}
fn main() {
    let mut xs: Vec<i64> = vec![7];
    let ys: Vec<i64> = vec![8];
    let mut c: (Option<&i64>, Option<&i64>) = (None, None);
    c.0 = Some(&xs[0]);
    put_b(&mut c, &ys[0]);
    for i in 0..4096 {
        xs.push(i);
    }
    println!("{}", match c.0 { Some(r) => *r, None => -1 });
}
