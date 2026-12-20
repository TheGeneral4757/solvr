//! Read the calculator's study stats (state.stats, see docs/state.md) into one summary Claude can use.

use chrono::Datelike;
use serde_json::{json, Map, Value};

/// Empty Lua tables are saved as `[]`, so treat a list as an empty map.
fn map(v: &Value) -> Map<String, Value> {
    v.as_object().cloned().unwrap_or_default()
}

fn count(v: &Value) -> u64 {
    v.as_u64().unwrap_or(0)
}

/// Biggest first, then by name.
fn ranked(m: &Map<String, Value>, key: &str) -> Vec<Value> {
    let mut l: Vec<(&String, u64)> = m.iter().map(|(k, v)| (k, count(v))).filter(|(_, n)| *n > 0).collect();
    l.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
    l.into_iter().map(|(k, n)| json!({ key: k, "count": n })).collect()
}

/// ISO week of today, "2026-W51".
pub fn this_week() -> String {
    let w = chrono::Local::now().iso_week();
    format!("{}-W{:02}", w.year(), w.week())
}

/// Summary of `state["stats"]`: totals, by solver, by topic (group), and weeks newest first.
/// A save without stats gives zeros.
pub fn summarize(state: &Value, current_week: &str) -> Value {
    let st = &state["stats"];
    let weeks_in = map(&st["w"]);
    let mut weeks: Vec<(&String, &Value)> = weeks_in.iter().collect();
    weeks.sort_by(|a, b| b.0.cmp(a.0));
    let weeks: Vec<Value> = weeks
        .into_iter()
        .map(|(wk, row)| {
            let by = map(row);
            let solved: u64 = by.values().map(count).sum();
            json!({ "week": wk, "solved": solved, "by_solver": ranked(&by, "solver") })
        })
        .collect();
    let this = weeks.iter().find(|w| w["week"] == current_week).map_or(0, |w| w["solved"].as_u64().unwrap_or(0));
    json!({
        "total": count(&st["n"]),
        "this_week": this,
        "current_week": current_week,
        "by_solver": ranked(&map(&st["s"]), "solver"),
        "by_topic": ranked(&map(&st["g"]), "topic"),
        "weeks": weeks,
    })
}

/// Plain text lines for the CLI.
pub fn text(v: &Value) -> String {
    let list = |k: &str, name: &str| {
        v[k].as_array().map_or(String::new(), |a| a.iter().map(|e| format!("  {} {}", e["count"], e[name].as_str().unwrap_or(""))).collect::<Vec<_>>().join("\n"))
    };
    let weeks = v["weeks"].as_array().map_or(String::new(), |a| a.iter().map(|w| format!("  {} {}", w["week"].as_str().unwrap_or(""), w["solved"])).collect::<Vec<_>>().join("\n"));
    format!("{} solved, {} this week ({})\nBy topic:\n{}\nBy solver:\n{}\nBy week:\n{}", v["total"], v["this_week"], v["current_week"].as_str().unwrap_or(""), list("by_topic", "topic"), list("by_solver", "solver"), weeks)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn summary_orders_and_totals() {
        let state = json!({"stats": {
            "n": 5,
            "s": {"quadratic": 3, "linreg": 2},
            "g": {"Quadratics": 3, "Stats": 2},
            "w": {"2026-W50": {"quadratic": 1, "linreg": 2}, "2026-W51": {"quadratic": 2}}}});
        let v = summarize(&state, "2026-W51");
        assert_eq!(v["total"], 5);
        assert_eq!(v["this_week"], 2);
        assert_eq!(v["by_solver"][0], json!({"solver": "quadratic", "count": 3}));
        assert_eq!(v["by_topic"][1], json!({"topic": "Stats", "count": 2}));
        assert_eq!(v["weeks"][0]["week"], "2026-W51");
        assert_eq!(v["weeks"][1]["solved"], 3);
        assert_eq!(v["weeks"][1]["by_solver"][0]["solver"], "linreg");
        assert!(text(&v).contains("5 solved, 2 this week"));
    }

    #[test]
    fn older_saves_and_empty_tables() {
        for state in [json!({}), json!(null), json!({"stats": []}), json!({"stats": {"n": 0, "s": [], "g": [], "w": []}})] {
            let v = summarize(&state, "2026-W51");
            assert_eq!(v["total"], 0);
            assert_eq!(v["this_week"], 0);
            assert!(v["by_solver"].as_array().unwrap().is_empty() && v["weeks"].as_array().unwrap().is_empty());
        }
    }

    #[test]
    fn current_week_looks_like_iso() {
        let w = this_week();
        assert!(w.len() == 8 && &w[4..6] == "-W", "{w}");
    }
}
