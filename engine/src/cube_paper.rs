use serde_json::Value;
pub fn paper(data: &Value, date: &str) -> String {
    let mut table = String::new();
    for r in data.as_array().unwrap() {
        table += &format!(
            "<tr><th scope=\"row\">{}</th><td>{}</td><td>{}</td><td>{}</td><td>{}</td></tr>\n",
            r["dimension"], r["host_edges"], r["checked"], r["maximum"], r["count"]
        );
    }
    include_str!("cube.html")
        .replace("{ROWS}", &table)
        .replace("{DATE}", date)
        .replace("{GRAPH}", crate::source::GRAPH)
        .replace("{STATUS}", crate::source::STATUS)
}
