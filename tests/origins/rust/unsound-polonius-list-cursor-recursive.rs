// Rust twin of tests/origins/unsound/polonius-list-cursor-recursive.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Node {
    v: i32,
    next: Option<Box<Node>>,
}
fn last(n: &mut Node) -> &mut Node {
    if n.next.is_some() {
        match &mut n.next {
            Some(b) => last(&mut **b),
            None => n,
        }
    } else {
        n
    }
}
fn main() {
    let mut list = Node { v: 1, next: Some(Box::new(Node { v: 2, next: None })) };
    let tail = last(&mut list);
    tail.v += 5;
    assert!(tail.v == 7);
    tail.next = Some(Box::new(Node { v: 9, next: None }));
    assert!(last(&mut list).v == 9);
}
