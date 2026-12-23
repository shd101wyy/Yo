// Rust twin of tests/origins/corpus/o7c-item-lends-self.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct W<'a> {
    xs: &'a i32,
    v: i32,
}
impl<'a> Iterator for W<'a> {
    type Item = &'a i32;
    fn next(&mut self) -> Option<&i32> {
        Some(&self.v)
    }
}
fn main() {
    let x = 1;
    let mut w = W { xs: &x, v: 2 };
    let _ = w.next();
}
