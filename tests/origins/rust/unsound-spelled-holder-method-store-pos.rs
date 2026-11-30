// Rust twin of tests/origins/unsound/spelled-holder-method-store-pos.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Keep<'p> {
    kept: Option<&'p i64>,
}
impl<'p> Keep<'p> {
    fn put(&mut self, v: &'p i64) {
        self.kept = Some(v);
    }
    fn get(&self) -> i64 {
        match self.kept {
            Some(r) => *r,
            None => -1,
        }
    }
}
fn grow(xs: &mut Vec<i64>) {
    for i in 0..4096 {
        xs.push(i);
    }
}
fn main() {
    let mut xs: Vec<i64> = vec![7];
    let mut c = Keep { kept: None };
    c.put(&xs[0]);
    println!("{}", c.get());
    grow(&mut xs);
    println!("{}", xs.len());
}
