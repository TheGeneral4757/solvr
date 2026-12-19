//! USB to one TI-Nspire CX II through libnspire. Lane B.

use crate::Result;
use anyhow::anyhow;
#[cfg(any(test, feature = "mock"))]
use anyhow::bail;

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct Entry {
    pub name: String,
    pub is_dir: bool,
    pub size: u64,
}

#[derive(Debug, Clone, PartialEq, serde::Serialize)]
pub struct Info {
    pub name: String,
    pub os: String,
    pub free: u64,
    pub total: u64,
}

/// Everything the rest of core needs from a calculator. `Calc` is the real one; tests use a mock.
pub trait Device {
    fn info(&self) -> Result<Info>;
    fn list(&self, dir: &str) -> Result<Vec<Entry>>;
    fn download(&self, path: &str) -> Result<Vec<u8>>;
    fn upload(&self, path: &str, data: &[u8]) -> Result<()>;
    fn mv(&self, from: &str, to: &str) -> Result<()>;
    fn mkdir(&self, path: &str) -> Result<()>;
    fn delete(&self, path: &str) -> Result<()>;
}

pub struct Calc {
    h: libnspire::Handle<rusb::GlobalContext>,
}

fn norm(p: &str) -> String {
    let t = p.trim_end_matches('/');
    if t.is_empty() { "/".into() } else if t.starts_with('/') { t.into() } else { format!("/{t}") }
}

fn lerr(e: libnspire::Error, path: &str) -> anyhow::Error {
    match e {
        libnspire::Error::DoesNotExist => anyhow!("not found on the calculator: {path}"),
        libnspire::Error::NoDevice => anyhow!("no calculator connected"),
        e => anyhow!("calculator error on {path}: {e}"),
    }
}

impl Calc {
    /// The first connected calculator.
    pub fn open() -> Result<Calc> {
        let dev = rusb::devices()?
            .iter()
            .find(|d| {
                d.device_descriptor().map_or(false, |x| {
                    x.vendor_id() == libnspire::VID
                        && (x.product_id() == libnspire::PID || x.product_id() == libnspire::PID_CX2)
                })
            })
            .ok_or_else(|| anyhow!("no calculator connected (check the USB cable and that it is on)"))?;
        let h = dev.open().map_err(|e| anyhow!("cannot open the calculator ({e}); on Linux check udev permissions"))?;
        Ok(Calc { h: libnspire::Handle::new(h).map_err(|e| lerr(e, "(connect)"))? })
    }
}

impl Device for Calc {
    fn info(&self) -> Result<Info> {
        let i = self.h.info().map_err(|e| lerr(e, "(info)"))?;
        Ok(Info { name: i.name, os: i.version.to_string(), free: i.free_storage, total: i.total_storage })
    }

    fn list(&self, dir: &str) -> Result<Vec<Entry>> {
        let dir = norm(dir);
        let l = self.h.list_dir(&dir).map_err(|e| lerr(e, &dir))?;
        Ok(l.iter()
            .map(|e| Entry {
                name: e.name().to_string_lossy().into_owned(),
                is_dir: e.entry_type() == libnspire::dir::EntryType::Directory,
                size: e.size(),
            })
            .collect())
    }

    fn download(&self, path: &str) -> Result<Vec<u8>> {
        let path = norm(path);
        let a = self.h.file_attr(&path).map_err(|e| lerr(e, &path))?;
        let mut buf = vec![0u8; a.size() as usize];
        let n = self.h.read_file(&path, &mut buf, &mut |_| {}).map_err(|e| lerr(e, &path))?;
        buf.truncate(n);
        Ok(buf)
    }

    fn upload(&self, path: &str, data: &[u8]) -> Result<()> {
        let path = norm(path);
        self.h.write_file(&path, data, &mut |_| {}).map_err(|e| lerr(e, &path))
    }

    fn mv(&self, from: &str, to: &str) -> Result<()> {
        let (f, t) = (norm(from), norm(to));
        self.h.move_file(&f, &t).map_err(|e| lerr(e, &f))
    }

    fn mkdir(&self, path: &str) -> Result<()> {
        let path = norm(path);
        self.h.create_dir(&path).map_err(|e| lerr(e, &path))
    }

    /// Files and (empty) directories.
    fn delete(&self, path: &str) -> Result<()> {
        let path = norm(path);
        let a = self.h.file_attr(&path).map_err(|e| lerr(e, &path))?;
        if a.entry_type() == libnspire::dir::EntryType::Directory {
            self.h.delete_dir(&path)
        } else {
            self.h.delete_file(&path)
        }
        .map_err(|e| lerr(e, &path))
    }
}

/// In-memory calculator for tests of other modules. Enable with the `mock` feature.
#[cfg(any(test, feature = "mock"))]
pub use mock::MockDevice;

#[cfg(any(test, feature = "mock"))]
mod mock {
    use super::*;
    use std::collections::{BTreeMap, BTreeSet};
    use std::sync::Mutex;

    #[derive(Default)]
    struct Fs {
        files: BTreeMap<String, Vec<u8>>,
        dirs: BTreeSet<String>,
    }

    pub struct MockDevice {
        total: u64,
        fs: Mutex<Fs>,
    }

    fn parent(p: &str) -> String {
        match p.rfind('/') {
            Some(0) | None => "/".into(),
            Some(i) => p[..i].into(),
        }
    }

    impl MockDevice {
        /// Empty calculator with `total` bytes of storage.
        pub fn new(total: u64) -> Self {
            MockDevice { total, fs: Mutex::new(Fs::default()) }
        }
        fn used(fs: &Fs) -> u64 {
            fs.files.values().map(|v| v.len() as u64).sum()
        }
        fn dir_ok(fs: &Fs, d: &str) -> bool {
            d == "/" || fs.dirs.contains(d)
        }
    }

    impl Default for MockDevice {
        /// 90 MB total, like a CX II.
        fn default() -> Self {
            Self::new(90_000_000)
        }
    }

    impl Device for MockDevice {
        fn info(&self) -> Result<Info> {
            let fs = self.fs.lock().unwrap();
            Ok(Info {
                name: "Mock CX II".into(),
                os: "6.4.0.74".into(),
                free: self.total.saturating_sub(Self::used(&fs)),
                total: self.total,
            })
        }

        fn list(&self, dir: &str) -> Result<Vec<Entry>> {
            let dir = norm(dir);
            let fs = self.fs.lock().unwrap();
            if !Self::dir_ok(&fs, &dir) {
                bail!("not found on the calculator: {dir}");
            }
            let mut out: Vec<Entry> = fs
                .dirs
                .iter()
                .filter(|d| parent(d) == dir)
                .map(|d| Entry { name: d.rsplit('/').next().unwrap().into(), is_dir: true, size: 0 })
                .collect();
            out.extend(fs.files.iter().filter(|(p, _)| parent(p) == dir).map(|(p, v)| Entry {
                name: p.rsplit('/').next().unwrap().into(),
                is_dir: false,
                size: v.len() as u64,
            }));
            Ok(out)
        }

        fn download(&self, path: &str) -> Result<Vec<u8>> {
            let path = norm(path);
            let fs = self.fs.lock().unwrap();
            fs.files.get(&path).cloned().ok_or_else(|| anyhow!("not found on the calculator: {path}"))
        }

        fn upload(&self, path: &str, data: &[u8]) -> Result<()> {
            let path = norm(path);
            let mut fs = self.fs.lock().unwrap();
            if !Self::dir_ok(&fs, &parent(&path)) || fs.dirs.contains(&path) {
                bail!("not found on the calculator: {path}");
            }
            let old = fs.files.get(&path).map_or(0, |v| v.len() as u64);
            if Self::used(&fs) - old + data.len() as u64 > self.total {
                bail!("calculator full: {} bytes needed", data.len());
            }
            fs.files.insert(path, data.to_vec());
            Ok(())
        }

        fn mv(&self, from: &str, to: &str) -> Result<()> {
            let (f, t) = (norm(from), norm(to));
            let mut fs = self.fs.lock().unwrap();
            if !Self::dir_ok(&fs, &parent(&t)) || fs.files.contains_key(&t) || fs.dirs.contains(&t) {
                bail!("cannot move to {t}");
            }
            // shortcut: files only, not directories
            let v = fs.files.remove(&f).ok_or_else(|| anyhow!("not found on the calculator: {f}"))?;
            fs.files.insert(t, v);
            Ok(())
        }

        fn mkdir(&self, path: &str) -> Result<()> {
            let path = norm(path);
            let mut fs = self.fs.lock().unwrap();
            if !Self::dir_ok(&fs, &parent(&path)) {
                bail!("not found on the calculator: {}", parent(&path));
            }
            if path == "/" || fs.files.contains_key(&path) || !fs.dirs.insert(path.clone()) {
                bail!("already exists: {path}");
            }
            Ok(())
        }

        fn delete(&self, path: &str) -> Result<()> {
            let path = norm(path);
            let mut fs = self.fs.lock().unwrap();
            if fs.files.remove(&path).is_some() {
                return Ok(());
            }
            if fs.dirs.contains(&path) {
                let pre = format!("{path}/");
                if fs.files.keys().chain(fs.dirs.iter()).any(|p| p.starts_with(&pre)) {
                    bail!("directory not empty: {path}");
                }
                fs.dirs.remove(&path);
                return Ok(());
            }
            bail!("not found on the calculator: {path}")
        }
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        #[test]
        fn roundtrip_list_move_delete() {
            let d = MockDevice::new(100);
            d.mkdir("/backup").unwrap();
            d.upload("/Solvr.tns", &[1; 40]).unwrap();
            assert_eq!(d.info().unwrap().free, 60);
            assert_eq!(d.download("/Solvr.tns").unwrap(), vec![1; 40]);
            d.mv("/Solvr.tns", "/backup/Solvr.tns").unwrap();
            let root = d.list("/").unwrap();
            assert_eq!(root, vec![Entry { name: "backup".into(), is_dir: true, size: 0 }]);
            assert_eq!(d.list("/backup/").unwrap()[0].size, 40);
            assert!(d.delete("/backup").is_err()); // not empty
            d.delete("/backup/Solvr.tns").unwrap();
            d.delete("/backup").unwrap();
            assert_eq!(d.info().unwrap().free, 100);
        }

        #[test]
        fn errors() {
            let d = MockDevice::new(10);
            assert!(d.download("/nope.tns").unwrap_err().to_string().contains("not found"));
            assert!(d.list("/nodir").is_err());
            assert!(d.upload("/nodir/a", &[0]).is_err());
            assert!(d.upload("/big", &[0; 11]).unwrap_err().to_string().contains("full"));
            d.upload("/a", &[0; 10]).unwrap();
            d.upload("/a", &[1; 10]).unwrap(); // overwrite fits
            assert!(d.delete("/zzz").is_err());
            d.mkdir("/x").unwrap();
            assert!(d.mkdir("/x").is_err());
        }
    }
}
