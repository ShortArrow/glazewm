use windows::{
  core::{HSTRING, PCWSTR},
  Win32::{
    Foundation::{ERROR_FILE_NOT_FOUND, ERROR_MORE_DATA},
    System::Registry::{RegGetValueW, HKEY_CURRENT_USER, RRF_RT_REG_SZ},
  },
};

/// Path of the per-user run-at-startup key under `HKEY_CURRENT_USER`.
const RUN_KEY: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";

/// Reads the string value `name` from the current user's `Run` key.
///
/// Returns `None` if the value does not exist.
pub(crate) fn run_key_value(name: &str) -> crate::Result<Option<String>> {
  let key = HSTRING::from(RUN_KEY);
  let name = HSTRING::from(name);
  let mut size_in_bytes = 0u32;

  // The first call only reports the size; the next reads into a buffer of
  // that size, and repeats if the value grew in between.
  loop {
    let mut buffer = vec![0u16; (size_in_bytes as usize).div_ceil(2)];

    // SAFETY: `key` and `name` are null-terminated wide strings that
    // outlive the call. `buffer` holds at least `size_in_bytes` bytes, and
    // no data pointer is passed while it is empty.
    let result = unsafe {
      RegGetValueW(
        HKEY_CURRENT_USER,
        PCWSTR(key.as_ptr()),
        PCWSTR(name.as_ptr()),
        RRF_RT_REG_SZ,
        None,
        if buffer.is_empty() {
          None
        } else {
          Some(buffer.as_mut_ptr().cast())
        },
        Some(&raw mut size_in_bytes),
      )
    };

    match result {
      Err(err) if err.code() == ERROR_FILE_NOT_FOUND.to_hresult() => {
        return Ok(None);
      }
      Err(err) if err.code() == ERROR_MORE_DATA.to_hresult() => {}
      Err(err) => return Err(err.into()),
      Ok(()) if buffer.is_empty() && size_in_bytes > 0 => {}
      Ok(()) => {
        let len =
          buffer.iter().position(|&c| c == 0).unwrap_or(buffer.len());
        return Ok(Some(String::from_utf16_lossy(&buffer[..len])));
      }
    }
  }
}
