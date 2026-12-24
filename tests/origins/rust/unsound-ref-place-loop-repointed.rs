// Rust twin of tests/origins/unsound/ref-place-loop-repointed.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Foo {
    n: i32,
}
struct W<'p, T> {
    r: &'p T,
}
fn wrap<'p, T>(x: &'p T) -> W<'p, T> {
    W { r: x }
}
fn main() {
    let a = Foo { n: 41 };
    let b = Foo { n: 7 };
    let mut r = &a;
    let mut w = wrap(&r);
    let mut i = 0;
    while i < 2 {
        println!("{}", w.r.n);
        r = &b;
        w = wrap(&r);
        i = i + 1;
    }
}
