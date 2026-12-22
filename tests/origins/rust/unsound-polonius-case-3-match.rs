// Rust twin of tests/origins/unsound/polonius-case-3-match.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Foo {
    n: i32,
    m: i32,
}
fn first_or_push(xs: &mut Vec<Foo>) -> &mut Foo {
    match xs.get_mut(0) {
        Some(r) => r,
        None => {
            xs.push(Foo { n: 1, m: 2 });
            match xs.get_mut(0) {
                Some(r2) => r2,
                None => panic!("no element"),
            }
        }
    }
}
fn main() {
    let mut xs = Vec::new();
    first_or_push(&mut xs).n = 7;
    let again = first_or_push(&mut xs);
    assert!(again.n + again.m == 9);
}
