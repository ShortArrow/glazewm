use std::{env, process::Command};

use anyhow::Context;
use wm_cli::start;
use wm_common::AppCommand;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
  let args = std::env::args().collect::<Vec<_>>();
  let app_command = AppCommand::parse_with_default(&args);

  match app_command {
    AppCommand::Start { .. } => {
      let exe_path = env::current_exe()?;
      let exe_dir = exe_path
        .parent()
        .context("Failed to resolve path to the current executable.")?
        .to_owned();

      // Main executable is either in the current directory (when running
      // debug/release builds) or in the parent directory when packaged.
      let main_path =
        [exe_dir.join("glazewm.exe"), exe_dir.join("../glazewm.exe")]
          .into_iter()
          .find(|path| path.exists() && *path != exe_path)
          .and_then(|path| path.to_str().map(ToString::to_string))
          .context("Failed to resolve path to the main executable.")?;

      // UIAccess applications can't be started directly, so we need to use
      // CMD to start it. The start command is used to avoid a long-running
      // CMD process in the background.
      let command_line = start_command_line(&main_path, &args[1..])?;
      spawn_cmd(&command_line)
        .context("Failed to start main executable.")?;

      Ok(())
    }
    _ => start(args).await,
  }
}

/// Builds the command line that `cmd` runs to start `main_path` with
/// `args`.
///
/// Every argument is wrapped in double quotes, so that `cmd` takes
/// characters such as `&`, `|`, `<`, `>` and `^` in a path literally.
///
/// Returns an error if an argument contains a double quote, which `cmd`
/// cannot take literally inside a quoted argument.
fn start_command_line(
  main_path: &str,
  args: &[String],
) -> anyhow::Result<String> {
  let mut command_line = String::from("/C start \"\"");
  for arg in
    std::iter::once(main_path).chain(args.iter().map(String::as_str))
  {
    anyhow::ensure!(
      !arg.contains('"'),
      "Argument contains a double quote: {arg}"
    );
    command_line.push_str(" \"");
    command_line.push_str(arg);
    command_line.push('"');
  }
  Ok(command_line)
}

/// Spawns `cmd` with `command_line` passed through without re-quoting.
#[cfg(windows)]
fn spawn_cmd(command_line: &str) -> std::io::Result<std::process::Child> {
  use std::os::windows::process::CommandExt;

  Command::new("cmd").raw_arg(command_line).spawn()
}

/// Spawns `cmd` with `command_line` as a single argument.
#[cfg(not(windows))]
fn spawn_cmd(command_line: &str) -> std::io::Result<std::process::Child> {
  Command::new("cmd").arg(command_line).spawn()
}

#[cfg(test)]
mod tests {
  use super::start_command_line;

  #[test]
  fn quotes_a_path_that_contains_an_ampersand() {
    let command_line = start_command_line(
      r"C:\Tom&Jerry\glazewm.exe",
      &[
        "start".to_string(),
        r"--config=C:\a&b\config.yaml".to_string(),
      ],
    )
    .unwrap();

    assert_eq!(
      command_line,
      r#"/C start "" "C:\Tom&Jerry\glazewm.exe" "start" "--config=C:\a&b\config.yaml""#
    );
  }

  #[test]
  fn refuses_an_argument_that_contains_a_double_quote() {
    assert!(start_command_line(
      r"C:\glazewm.exe",
      &[r#"--config=a" & calc & ""#.to_string()]
    )
    .is_err());
  }
}
