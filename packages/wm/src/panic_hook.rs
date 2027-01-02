use std::panic::PanicHookInfo;

/// Installs a panic hook that writes the panic's message, thread and
/// location to the error log before running the default hook.
///
/// Release builds on Windows have no console, so without this the
/// default hook's output is lost and `errors.log` says nothing.
///
/// Must be called after the global `tracing` subscriber is set.
pub fn install() {
  let default_hook = std::panic::take_hook();

  std::panic::set_hook(Box::new(move |info| {
    log_panic(info);
    default_hook(info);
  }));
}

/// Logs a panic at error level with its message, thread and location.
fn log_panic(info: &PanicHookInfo) {
  let message = info
    .payload()
    .downcast_ref::<&str>()
    .copied()
    .or_else(|| {
      info.payload().downcast_ref::<String>().map(String::as_str)
    })
    .unwrap_or("(non-string payload)");

  let location = info.location().map_or_else(
    || "unknown location".to_string(),
    |location| format!("{}:{}", location.file(), location.line()),
  );

  let thread = std::thread::current();

  tracing::error!(
    "Panicked on thread '{}' at {}: {}",
    thread.name().unwrap_or("unnamed"),
    location,
    message
  );
}

#[cfg(test)]
mod tests {
  use std::{
    io::Write,
    sync::{Arc, Mutex},
  };

  use super::*;

  #[derive(Clone, Default)]
  struct Buffer(Arc<Mutex<Vec<u8>>>);

  impl Write for Buffer {
    fn write(&mut self, bytes: &[u8]) -> std::io::Result<usize> {
      self.0.lock().unwrap().extend_from_slice(bytes);
      Ok(bytes.len())
    }

    fn flush(&mut self) -> std::io::Result<()> {
      Ok(())
    }
  }

  #[test]
  fn logs_message_and_location_at_error_level() {
    let buffer = Buffer::default();
    let writer = buffer.clone();
    let subscriber = tracing_subscriber::fmt()
      .with_writer(move || writer.clone())
      .with_max_level(tracing::Level::ERROR)
      .with_ansi(false)
      .finish();

    tracing::subscriber::with_default(subscriber, || {
      let previous = std::panic::take_hook();
      std::panic::set_hook(Box::new(log_panic));
      let _ = std::panic::catch_unwind(|| panic!("boom {}", 7));
      std::panic::set_hook(previous);
    });

    let output = String::from_utf8(buffer.0.lock().unwrap().clone())
      .unwrap_or_default();
    assert!(output.contains("ERROR"), "{output}");
    assert!(output.contains("boom 7"), "{output}");
    assert!(output.contains("panic_hook.rs:"), "{output}");
  }
}
