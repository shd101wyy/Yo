// Rust twin of tests/origins/unsound/destructured-holder-other-origin-returned.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Two<'p, 'q> {
    a: &'p mut String,
    b: &'q mut String,
}
impl<'p, 'q> Two<'p, 'q> {
    fn pick(self) -> &'p mut String {
        let Two { a, b } = self;
        b
    }
}
fn main() {
    let mut s = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
    let mut r: Option<&mut String> = None;
    {
        let mut t = String::from("0123456789abcdefghijklmnopqrstuvwxyz");
        r = Some(Two { a: &mut s, b: &mut t }.pick());
    }
    if let Some(x) = r {
        println!("OUT: {}", x);
    }
}
