use extendr_api::Result as ERResult;
use extendr_api::SEXP;
use extendr_api::prelude::*;
use std::cell::RefCell;
use std::collections::HashMap;
use std::ffi::{c_char, c_void};
use std::sync::OnceLock;

type GetProp = unsafe extern "C" fn(SEXP, SEXP) -> SEXP;

// SEXP points at an opaque R struct; only the pointer crosses the boundary.
#[allow(improper_ctypes)]
unsafe extern "C" {
    fn R_GetCCallable(package: *const c_char, name: *const c_char) -> *const c_void;
    fn R_tryCatchError(
        body: unsafe extern "C" fn(*mut c_void) -> SEXP,
        bdata: *mut c_void,
        handler: unsafe extern "C" fn(SEXP, *mut c_void) -> SEXP,
        hdata: *mut c_void,
    ) -> SEXP;
}

static GET_PROP: OnceLock<GetProp> = OnceLock::new();

thread_local! {
    static PROP_NAMES: RefCell<HashMap<&'static str, Robj>> = RefCell::new(HashMap::new());
}

fn get_prop_fn() -> GetProp {
    *GET_PROP.get_or_init(|| unsafe {
        let ptr = R_GetCCallable(c"S7".as_ptr(), c"S7_get_prop".as_ptr());
        std::mem::transmute::<*const c_void, GetProp>(ptr)
    })
}

struct PropCall {
    f: GetProp,
    object: SEXP,
    name: SEXP,
}

struct PropError {
    failed: bool,
    condition: SEXP,
}

unsafe extern "C" fn prop_body(data: *mut c_void) -> SEXP {
    let call = unsafe { &*(data as *const PropCall) };
    unsafe { (call.f)(call.object, call.name) }
}

unsafe extern "C" fn prop_handler(condition: SEXP, data: *mut c_void) -> SEXP {
    let err = unsafe { &mut *(data as *mut PropError) };
    err.failed = true;
    err.condition = condition;
    condition
}

fn condition_message(condition: &Robj) -> String {
    condition
        .as_list()
        .and_then(|l| l.iter().find(|(n, _)| *n == "message").map(|(_, v)| v))
        .and_then(|m| m.as_str().map(str::to_string))
        .unwrap_or_else(|| "unknown error".to_string())
}

/// Read an S7 property through S7's native API (`S7_get_prop`), so custom
/// getters run exactly as `prop()` would run them. An R error raised by a
/// getter is caught with `R_tryCatchError` and returned as an `Err` rather
/// than unwinding through Rust frames.
pub fn prop(object: &Robj, name: &'static str) -> ERResult<Robj> {
    let name_robj = PROP_NAMES.with(|cache| {
        cache
            .borrow_mut()
            .entry(name)
            .or_insert_with(|| Robj::from(name))
            .clone()
    });
    let mut call = PropCall {
        f: get_prop_fn(),
        object: unsafe { object.get() },
        name: unsafe { name_robj.get() },
    };
    let mut err = PropError {
        failed: false,
        condition: unsafe { object.get() },
    };
    let out = unsafe {
        R_tryCatchError(
            prop_body,
            &mut call as *mut PropCall as *mut c_void,
            prop_handler,
            &mut err as *mut PropError as *mut c_void,
        )
    };
    let out = unsafe { Robj::from_sexp(out) };
    if err.failed {
        return Err(Error::Other(format!(
            "reading @{name}: {}",
            condition_message(&out)
        )));
    }
    Ok(out)
}

/// The entry of `known` that an S7 object dispatches on: the most specific
/// `q2r::<name>` in its class vector with `<name>` in `known`. Walking the
/// whole vector (rather than taking its first `q2r::` entry) lets a user
/// subclass resolve to the q2r class it extends, even when it is itself
/// registered under `q2r::` (as classes defined in tests are).
pub fn q2r_class(object: &Robj, known: &[&'static str]) -> Option<&'static str> {
    object.class()?.find_map(|c| {
        let name = c.strip_prefix("q2r::")?;
        known.iter().copied().find(|k| *k == name)
    })
}

/// The first entry of an object's class vector, for error messages.
pub fn class_label(object: &Robj) -> String {
    object
        .class()
        .and_then(|mut c| c.next().map(str::to_string))
        .unwrap_or_else(|| format!("{:?}", object.rtype()))
}
