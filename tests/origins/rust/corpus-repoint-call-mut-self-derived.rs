// Rust twin of tests/origins/corpus/repoint-call-mut-self-derived.yo (G-C: the oracle where the models coincide)
#![allow(warnings)]
struct Node {
    v: i32,
    next: Option<Box<Node>>,
}
fn step(n: &mut Node) -> &mut Node {
    if n.next.is_some() {
        n.next.as_mut().unwrap()
    } else {
        n
    }
}
fn last(head: &mut Node) -> &mut Node {
    let mut cur = head;
    while cur.next.is_some() {
        cur = step(cur);
    }
    cur
}
fn main() {
    let mut list = Node { v: 1, next: Some(Box::new(Node { v: 2, next: None })) };
    let tail = last(&mut list);
    tail.v = 3;
}
