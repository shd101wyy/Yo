// Rust twin of tests/origins/unsound/holder-copy-from-joined-holder.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn copy_into<'p>(dst: &mut Option<&'p i64>, src: &Option<&'p i64>) {
    *dst = *src;
}
fn main() {
    let mut xs: Vec<i64> = vec![7];
    let mut d: Option<&i64> = None;
    d = Some(&xs[0]);
    let mut c: Option<&i64> = None;
    copy_into(&mut c, &d);
    for i in 0..4096 {
        xs.push(i);
    }
    println!("{}", match c { Some(r) => *r, None => -1 });
}
