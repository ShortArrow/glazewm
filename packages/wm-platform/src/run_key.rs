use crate::platform_impl;

/// Reads the string value `name` from the current user's run-at-startup
/// registry key (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`).
///
/// Returns `None` if the value does not exist.
///
/// # Platform-specific
///
/// - **Windows**: Reads the registry.
/// - **macOS**: Not available.
#[cfg(target_os = "windows")]
pub fn run_key_value(name: &str) -> crate::Result<Option<String>> {
  platform_impl::run_key_value(name)
}
