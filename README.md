# Codex Desktop Isolator

Run two isolated Windows Codex desktop instances side by side while sharing one
installed application package.

The common setup is:

- **Default instance:** keeps the normal `%USERPROFILE%\.codex` profile, for
  example a Codex desktop configured to use DeepSeek.
- **Isolated instance:** uses a separate `CODEX_HOME` and Electron user-data
  directory, so it can sign in to a different account, such as ChatGPT Plus,
  without sharing authentication, settings, or project state with the default
  profile.

The installer also adds clearly named folder context-menu entries and optional
desktop shortcuts. A selected folder is passed to the correct instance with
Codex Desktop's `--open-project` argument.

> [!WARNING]
> This is an unofficial community project. It relies on desktop runtime
> behavior that is not part of a documented public multi-profile API. The
> current implementation was tested with Codex Desktop
> `26.1218.6710.0` on Windows 11. A future application update may require
> changes.

## Features

- Two independent desktop instances from one installed Codex package
- Separate login state, configuration, project state, caches, and history
- Custom display names and storage paths
- Optional proxy override for the isolated instance only
- Folder context-menu entries for both instances
- Desktop shortcuts for both instances
- No duplication of the large application installation
- No API keys or authentication data are copied between profiles
- Uninstall script with optional isolated-profile cleanup

## Requirements

- Windows 11
- The Codex desktop application (`OpenAI.Codex`) installed and started at least
  once
- Windows PowerShell 5.1 or later
- A default profile already configured the way you want it

For the DeepSeek example, configure the default Codex desktop with the provider
setup described by DeepSeek first. This project does not modify or embed that
provider configuration.

## Install

Clone the repository and run the installer from PowerShell:

```powershell
git clone https://github.com/ZhuangHT-1201/codex-desktop-isolator.git
cd codex-desktop-isolator
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
```

The default installation creates:

| Item | Default location or label |
| --- | --- |
| Program files | `%LOCALAPPDATA%\CodexDesktopIsolator` |
| Default Codex home | `%USERPROFILE%\.codex` |
| Isolated Codex home | `%USERPROFILE%\.codex-official` |
| Isolated Electron data | `%LOCALAPPDATA%\CodexDesktopIsolator\official-user-data` |
| Isolated proxy | Direct by default; configurable with `-IsolatedProxyUrl` |
| Default menu label | `Open with Codex DeepSeek` |
| Isolated menu label | `Open with Codex Official` |

The installer does not launch either application. Start the isolated shortcut
or context-menu entry and sign in to the desired account on first use.

### Custom configuration

Every important name and path can be changed:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 `
  -InstallDir "$env:LOCALAPPDATA\CodexDesktopIsolator" `
  -DefaultCodexHome "$env:USERPROFILE\.codex" `
  -IsolatedCodexHome "$env:USERPROFILE\.codex-plus" `
  -IsolatedUserData "$env:LOCALAPPDATA\CodexDesktopIsolator\plus-user-data" `
  -IsolatedProxyUrl "http://127.0.0.1:10809" `
  -DefaultLabel "Open with Codex (DeepSeek)" `
  -IsolatedLabel "Open with Codex Plus" `
  -DefaultShortcutName "Codex DeepSeek.lnk" `
  -IsolatedShortcutName "Codex Plus.lnk"
```

To install only the program files:

```powershell
.\Install.ps1 -NoContextMenu -NoDesktopShortcuts
```

Running the installer again updates the installed scripts and registrations.

### Per-instance proxy

Some networks require a local HTTP proxy for `chatgpt.com`, while the default
provider should remain direct. Configure the proxy only for the isolated
instance:

```powershell
.\Install.ps1 -IsolatedProxyUrl "http://127.0.0.1:10809"
```

The launcher injects these variables into the isolated process tree only:

```text
HTTP_PROXY, HTTPS_PROXY, ALL_PROXY
http_proxy, https_proxy, all_proxy
NO_PROXY=localhost,127.0.0.1,::1
no_proxy=localhost,127.0.0.1,::1
```

The proxy URL must match the HTTP proxy exposed by your proxy client. A local
SOCKS-only port is not sufficient unless the client also exposes an HTTP proxy
or Codex is configured to use the SOCKS URL directly. The default instance
keeps its existing environment and is not routed through this override.

After changing the setting, fully quit and reopen the isolated instance so the
new process inherits the environment. The proxy client's own routing rules
still decide which remote destinations use a proxy node.

## Use

### Desktop shortcuts

The installer creates two shortcuts on the desktop. The default shortcut opens
the existing profile. The isolated shortcut opens the separate profile.

### Folder context menu

Right-click a folder, or right-click the empty background inside a folder. On
Windows 11, select **Show more options**. The two labeled entries appear at the
top of the classic menu:

- **Open with Codex DeepSeek** opens the selected folder in the default profile.
- **Open with Codex Official** opens the selected folder in the isolated profile.

The original signed-in-package entry from OpenAI is left untouched. Windows 11
only permits ordinary per-user shell verbs in the expanded classic area. A
first-level modern-menu extension would require a signed packaged shell
extension.

### Command line

The installed entry point can also be called directly:

```powershell
$entry = "$env:LOCALAPPDATA\CodexDesktopIsolator\src\CodexDesktop.ps1"

powershell -NoProfile -ExecutionPolicy Bypass -File $entry `
  -Mode Default `
  -Workspace "C:\path\to\project"

powershell -NoProfile -ExecutionPolicy Bypass -File $entry `
  -Mode Isolated `
  -Workspace "C:\path\to\project"
```

Omit `-Workspace` to open the application without adding a project.

## Uninstall

Remove menu entries, shortcuts, and installed program files:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Uninstall.ps1
```

Also remove the isolated profile, including its login state and history:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Uninstall.ps1 -RemoveProfileData
```

The default Codex home and the application installed by OpenAI are never
removed.

## How it works

See [docs/how-it-works.md](docs/how-it-works.md) for the launch mechanism,
argument handling, registry layout, and tested environment.

In short, the isolated launcher starts a PowerShell process inside the signed
Codex package context, sets a separate `CODEX_HOME` and
`CODEX_ELECTRON_USER_DATA_PATH`, and then launches the desktop executable with
its own Electron `--user-data-dir`.

## Security and privacy

- The default Codex `config.toml` may contain an API key in plain text. This
  project never copies it into the isolated profile.
- Do not post `config.toml`, `auth.json`, launch logs, or database files in a
  GitHub issue.
- The isolated profile is a new local profile. Sign in to it manually.
- API-provider billing and ChatGPT subscription billing remain separate.

## Compatibility and limitations

- The package family and executable are resolved from the installed
  `OpenAI.Codex` package. No version-specific WindowsApps path is stored.
- The isolated instance deliberately bypasses Electron's normal single-instance
  lock by using a distinct user-data directory.
- Both windows use the same application binaries and resources; only their
  state directories are separate.
- Taskbar grouping, native notifications, or operating-system activation may
  still associate both windows with the same installed application identity.
- This project does not bypass authentication, subscriptions, rate limits, or
  provider terms.

## License

MIT. See [LICENSE](LICENSE).
