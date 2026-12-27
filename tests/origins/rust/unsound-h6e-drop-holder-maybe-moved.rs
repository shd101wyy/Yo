// Rust twin of tests/origins/unsound/h6e-drop-holder-maybe-moved.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
use std::rc::Rc;
struct X {
    s: String,
}
struct H<'a> {
    r: &'a Rc<X>,
}
impl<'a> Drop for H<'a> {
    fn drop(&mut self) {
        println!("H dropped, read len {}", self.r.s.len());
    }
}
impl<'a> H<'a> {
    fn finish(self) {}
}
fn sink(v: Rc<X>) {
    println!("sink {}", v.s.len());
}
fn main() {
    let y = Rc::new(X { s: String::from("0123456789abcdefghijklmnopqrstuvwxyz") });
    let h = H { r: &y };
    let c = std::hint::black_box(false);
    if c {
        h.finish();
    }
    sink(y);
    println!("end of main");
}
