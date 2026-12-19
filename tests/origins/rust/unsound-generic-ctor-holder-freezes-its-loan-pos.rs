// Rust twin of tests/origins/unsound/generic-ctor-holder-freezes-its-loan-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Ent<'p, V> {
    m: &'p mut Vec<V>,
}
impl<'p, V> Ent<'p, V> {
    fn first(self) -> &'p mut V {
        &mut self.m[0]
    }
}
fn mk<'m, V>(m: &'m mut Vec<V>) -> Ent<'m, V> {
    Ent { m }
}
fn main() {
    let mut xs: Vec<String> = Vec::new();
    xs.push(String::from("0123456789abcdefghijklmnopqrstuvwxyz"));
    let e = mk(&mut xs);
    let r = e.first();
    r.push_str("!");
    println!("OUT: {}", r);
    for _ in 0..64 {
        xs.push(String::from("0123456789abcdefghijklmnopqrstuvwxyz"));
    }
    println!("OUT: {}", xs.len());
}
