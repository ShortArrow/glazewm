# Behaviour table: user config file

Each row is one action a user can take on the config file, written as Given / When / Then.
Pinned means a test asserts the Then; the test name is given.

| # | Given | When | Then | Pinned by |
|---|-------|------|------|-----------|
| C1 | No file at the config path, and its parent directories do not exist | GlazeWM starts | The parent directories are created, the sample config is written there, and the sample is loaded | `user_config::tests::creates_the_sample_config_and_its_directories_when_missing` |
| C2 | The config file holds invalid YAML | GlazeWM starts | Startup fails with an error, and the file's content is unchanged | `user_config::tests::leaves_an_invalid_config_untouched` |
| C3 | GlazeWM is running with a valid config, then the file is edited into invalid YAML | The user reloads the config | Reload fails with an error, and the previously loaded config stays in effect | `user_config::tests::reload_keeps_the_previous_config_when_the_file_becomes_invalid` |
| C4 | The config path names a directory | GlazeWM starts | Startup fails with "Unable to read config file.", and the directory is unchanged | `user_config::tests::reports_an_error_when_the_path_is_a_directory` |
| C5 | GlazeWM is running, then the config file is deleted or moved | The user reloads the config | The sample config is written to the path and loaded, replacing the user's keybindings without warning | Not pinned |
| C6 | No `--config` argument, `GLAZEWM_CONFIG_PATH` is set | GlazeWM starts | The path from the variable is used | Not pinned (a test would have to set a process-wide variable) |
