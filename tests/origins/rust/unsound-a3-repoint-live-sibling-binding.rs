// Rust twin of tests/origins/unsound/a3-repoint-live-sibling-binding.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
enum Pair<T> {
    Two { l: Option<Box<T>>, tag: i32 },
}
struct PNode {
    v: i32,
    kids: Pair<PNode>,
}
fn main() {
    let mut root: Pair<PNode> = Pair::Two { l: Some(Box::new(PNode { v: 1, kids: Pair::Two { l: None, tag: 0 } })), tag: 0 };
    let mut cur = &mut root;
    match cur {
        Pair::Two { l, tag } => match l {
            Some(b) => {
                cur = &mut b.kids;
                *tag = 1;
            }
            None => (),
        },
    }
    match cur {
        Pair::Two { l: _, tag: t } => {
            *t = 9;
        }
    }
    println!("{}", 0);
}
