// Rust twin of tests/origins/unsound/elided-holder-param-store.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
use std::rc::Rc;
struct X {
    s: String,
}
fn mk() -> Rc<X> {
    Rc::new(X { s: String::from("0123456789abcdefghijklmnopqrstuvwxyz") })
}
struct H<'a> {
    r: &'a Rc<X>,
    n: i32,
}
fn stash(dst: &mut Option<H>, h: H) {
    *dst = Some(h);
}
fn main() {
    let mut o: Option<H> = None;
    {
        let y = mk();
        stash(&mut o, H { r: &y, n: 0 });
    }
    match &o {
        Some(h) => println!("OUT: {}", h.r.s.len()),
        None => (),
    }
}
