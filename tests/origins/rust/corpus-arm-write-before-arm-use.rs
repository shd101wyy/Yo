// Rust twin of tests/origins/corpus/arm-write-before-arm-use.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
fn f(c: bool) -> i32 {
    let mut x = 1;
    let r = &mut x;
    if c {
        x = 3;
    } else {
        *r = 2;
    }
    x
}
fn main() {
    let _ = f(true) + f(false);
}
