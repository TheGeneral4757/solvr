//! Read and change the saved state inside the calculator's `/Solvr.tns`.
//! Every write downloads the file first and changes only the state.

use crate::{tns, usb::Device, Result, State};
use anyhow::{anyhow, bail};
use serde_json::{json, Map, Value};

pub const PATH: &str = "/Solvr.tns";
pub const MAX_ITEMS: usize = 50;
pub const MAX_BODY: usize = 4000;

pub fn read(dev: &dyn Device) -> Result<Option<State>> {
    tns::read_state(&dev.download(PATH)?)
}

/// Download, apply `f` to the state (an empty one if none was saved), write it back, upload.
pub(crate) fn modify(dev: &dyn Device, f: impl FnOnce(&mut Map<String, Value>) -> Result<()>) -> Result<()> {
    let bytes = dev.download(PATH)?;
    let mut st = match tns::read_state(&bytes)? {
        Some(Value::Object(m)) => m,
        Some(Value::Array(a)) if a.is_empty() => Map::new(), // empty Lua table reads as []
        Some(_) => bail!("saved state is not a table"),
        None => Map::new(),
    };
    f(&mut st)?;
    dev.upload(PATH, &tns::write_state(&bytes, &Value::Object(st))?)
}

/// A table slot that may read back as `[]` when empty.
fn table<'a>(m: &'a mut Map<String, Value>, key: &str) -> Result<&'a mut Map<String, Value>> {
    let v = m.entry(key).or_insert_with(|| json!({}));
    if matches!(v, Value::Array(a) if a.is_empty()) {
        *v = json!({});
    }
    v.as_object_mut().ok_or_else(|| anyhow!("state.{key} is not a table"))
}

/// Merge `fields` into the state's `link` table and upload.
pub fn set_link(dev: &dyn Device, fields: Map<String, Value>) -> Result<()> {
    modify(dev, |st| {
        table(st, "link")?.extend(fields);
        Ok(())
    })
}

/// Append an Inbox item. `kind` is note, doc or problem; `by` is james or claude.
/// Returns the new id. Refuses (never truncates) past the calculator's caps.
pub fn add_inbox(dev: &dyn Device, kind: &str, title: &str, body: &str, by: &str) -> Result<String> {
    if body.chars().count() > MAX_BODY {
        bail!("inbox body is {} characters, the limit is {MAX_BODY}", body.chars().count());
    }
    let mut id = String::new();
    modify(dev, |st| {
        let list = st.entry("inbox").or_insert_with(|| json!([]));
        let items = list.as_array_mut().ok_or_else(|| anyhow!("state.inbox is not a list"))?;
        if items.len() >= MAX_ITEMS {
            bail!("inbox is full ({MAX_ITEMS} items); open or clear some on the calculator first");
        }
        let stamp = chrono::Local::now().format("%Y%m%d%H%M%S").to_string();
        let taken = |s: &str| items.iter().any(|i| i["id"] == s);
        id = stamp.clone();
        for n in 2.. {
            if !taken(&id) {
                break;
            }
            id = format!("{stamp}-{n}");
        }
        items.push(json!({"id": id, "kind": kind, "title": title, "body": body,
            "date": crate::log::now(), "by": by, "opened": false}));
        Ok(())
    })?;
    Ok(id)
}
