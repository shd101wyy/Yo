// Rust twin of tests/origins/unsound/elided-holder-generic-store.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct V<'a, T> {
    xs: &'a T,
    n: i32,
}
fn stash(dst: &mut Option<V<String>>, v: V<String>) {
    *dst = Some(v);
}
fn main() {
    let mut o: Option<V<String>> = None;
    {
        let y = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
        stash(&mut o, V { xs: &y, n: 0 });
    }
    match &o {
        Some(v) => println!("OUT: {}", v.xs.len()),
        None => (),
    }
}
