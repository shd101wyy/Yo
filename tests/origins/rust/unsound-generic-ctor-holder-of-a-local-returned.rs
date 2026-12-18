// Rust twin of tests/origins/unsound/generic-ctor-holder-of-a-local-returned.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct View<'p, V> {
    r: &'p V,
}
impl<'p, V> View<'p, V> {
    fn get(&self) -> &'p V {
        self.r
    }
}
fn view<'r, V>(r: &'r V) -> View<'r, V> {
    View { r }
}
fn dangle<'t>(t: &'t String) -> View<'t, String> {
    let s = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
    view(&s)
}
fn main() {
    let t = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
    let v = dangle(&t);
    println!("OUT: {}", v.get());
}
