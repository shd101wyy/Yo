// Rust twin of tests/origins/unsound/p1b-repoint-call-mut-self-derived-two-stmt.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Node {
    name: String,
    v: i64,
}
fn stepm(n: &mut Node) -> &mut Node {
    n
}
fn main() {
    let mut x = Node { name: String::from("0123456789abcdefghijklmnopqrstuvwxyz"), v: 1 };
    let mut m = &mut x;
    let t = stepm(m);
    m = t;
    m.v = m.v + 1;
    println!("OUT: {}", x.v);
}
