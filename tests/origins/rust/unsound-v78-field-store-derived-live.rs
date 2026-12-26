// Rust twin of tests/origins/unsound/v78-field-store-derived-live.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
use std::rc::Rc;
struct X {
    s: String,
}
fn mk() -> Rc<X> {
    Rc::new(X { s: String::from("0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz") })
}
struct H<'a> {
    r: &'a Rc<X>,
    n: i32,
}
fn main() {
    let z = mk();
    let y = mk();
    let mut h = H { r: &z, n: 0 };
    let d = &h.r.s;
    h.r = &y;
    println!("OUT: {}", d.len());
}
