//! Read-only check against a plugged-in calculator: `cargo test -- --ignored`.
use core_link::usb::{Calc, Device};

#[test]
#[ignore]
fn real_info_and_list() {
    let c = Calc::open().unwrap();
    let i = c.info().unwrap();
    println!("{i:?}");
    assert!(i.total > 0 && i.os.split('.').count() == 4);
    println!("{:?}", c.list("/").unwrap());
    assert!(c.list("/no-such-dir").is_err());
}
