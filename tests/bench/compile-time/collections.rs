use std::collections::HashMap;

fn main() {
    let words: Vec<String> = vec!["one".to_string(), "two".to_string(), "one".to_string()];
    let mut counts: HashMap<String, usize> = HashMap::new();
    for w in &words {
        *counts.entry(w.clone()).or_insert(0) += 1;
    }
    println!("{} words, {} of them different", words.len(), counts.len());
}
