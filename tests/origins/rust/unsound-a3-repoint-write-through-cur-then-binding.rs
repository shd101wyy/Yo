// Rust twin of tests/origins/unsound/a3-repoint-write-through-cur-then-binding.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct BNode {
    value: i32,
    next: Option<Box<BNode>>,
}
struct BList {
    head: Option<Box<BNode>>,
}
fn main() {
    let mut l1 = BList { head: Some(Box::new(BNode { value: 1, next: Some(Box::new(BNode { value: 2, next: None })) })) };
    let mut cur = &mut l1.head;
    match cur {
        Some(n) => {
            cur = &mut n.next;
            *cur = None;
            n.value = 7;
        }
        None => (),
    }
    println!("{}", l1.head.is_some());
}
