# IPC server accepts commands from any local user

Status: not fixed in this fork. Kept here to offer upstream later.

## Finding

The IPC server binds a TCP listener on `127.0.0.1:6123` ([`packages/wm/src/ipc_server.rs` lines 47–48 at 5709ad0](https://github.com/glzr-io/glazewm/blob/5709ad0a3c7c386bbc3e38166a865ffc12937515/packages/wm/src/ipc_server.rs#L47-L48)).
`handle_connection` performs no authentication and forwards every text message as a command, including `shell-exec`.

## Threat

- Who sets the value: any process that can open a TCP connection to the loopback address. The loopback interface is shared by every user session on a Windows host, so this includes other users logged on to the same machine (Remote Desktop, a terminal server, a shared PC, fast user switching).
- Realistic path: another logged-on user connects to `ws://127.0.0.1:6123` and sends `command shell-exec <program>`.
- What is lost: arbitrary command execution as the user running GlazeWM. Processes of the same user already hold that privilege, so the loss is the boundary between users.
- Not affected: a machine used by a single person.

## Why it is not fixed in this fork

The threat needs a second user logged on to the same PC.
Both fixes below change the IPC transport or handshake, so every IPC client (the CLI, Zebar, yasb and third-party tools) would stop working with upstream GlazeWM until it is changed too.

## Possible fixes

- A named pipe whose ACL grants access only to the current user's SID.
- A random token written to a file readable only by the current user, required in the websocket handshake.

## Related

- glzr-io/glazewm#1437 changes the one-instance-per-machine assumption to one instance per Windows user, which makes the shared loopback port more relevant.
