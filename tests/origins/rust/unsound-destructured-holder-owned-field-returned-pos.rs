// Rust twin of tests/origins/unsound/destructured-holder-owned-field-returned-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Ent<'p> {
    m: &'p mut String,
    k: String,
}
impl<'p> Ent<'p> {
    fn take(self) -> &'p mut String {
        let Ent { m, k } = self;
        m.push_str(&k);
        m
    }
}
fn main() {
    let mut s = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
    let r = Ent { m: &mut s, k: String::from("0123456789abcdefghijklmnopqrstuvwxyz") }.take();
    println!("OUT: {}", r);
}
