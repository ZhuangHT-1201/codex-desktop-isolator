# How it works

## Design goal

The Codex desktop application normally has one default state area:

- `%USERPROFILE%\.codex` for the CLI-compatible home
- the Electron application data directory under `%APPDATA%`

Changing `config.toml` switches the active provider, but both modes share the
same state area and only one desktop instance can normally own it. This project
gives the second mode its own state areas.

## Isolated launch sequence

1. `Install.ps1` finds the installed `OpenAI.Codex` package with
   `Get-AppxPackage`.
2. It copies the small launcher scripts to the installation directory and saves
   the selected paths in `settings.json`.
3. It registers per-user context-menu commands and optional desktop shortcuts.
4. When invoked, `src/CodexDesktop.ps1` selects the default or isolated paths.
5. `Invoke-CodexDesktopInstance` resolves the current package location and
   builds a short PowerShell script.
6. The script is UTF-16LE encoded as Base64 and passed to
   `Invoke-CommandInDesktopPackage`.
7. The in-package PowerShell process sets the environment, then starts the
   packaged desktop executable.

For the isolated mode, the child process receives:

```text
CODEX_HOME=<isolated Codex home>
CODEX_ELECTRON_USER_DATA_PATH=<isolated Electron data>
--user-data-dir=<isolated Electron data>
```

For the default mode, the child receives:

```text
CODEX_HOME=%USERPROFILE%\.codex
```

and `CODEX_ELECTRON_USER_DATA_PATH` is removed from its environment. This keeps
the normal single-instance behavior of the default profile.

When `-IsolatedProxyUrl` is configured, the isolated child process also gets
uppercase and lowercase `HTTP_PROXY`, `HTTPS_PROXY`, and `ALL_PROXY` variables,
plus `NO_PROXY` exclusions for loopback addresses. The default child never gets
these overrides. This makes proxy routing a property of the isolated process
tree instead of a global Windows or application setting.

## Opening a folder

When a workspace path is supplied, the launcher verifies that it is an existing
directory and adds:

```text
--open-project "<absolute folder path>"
```

The application registers the folder as a local project in the selected state
area. Authentication and configuration are not shared by the two state areas.

## Windows registry layout

The installer writes only under the current user:

```text
HKCU\Software\Classes\Directory\shell\CodexDesktopIsolator.Default.OpenFolder
HKCU\Software\Classes\Directory\shell\CodexDesktopIsolator.Isolated.OpenFolder
HKCU\Software\Classes\Directory\Background\shell\CodexDesktopIsolator.Default.OpenFolder
HKCU\Software\Classes\Directory\Background\shell\CodexDesktopIsolator.Isolated.OpenFolder
```

Each key contains a label, icon, position, and command. No administrator access
or machine-wide registry change is required.

## Why the package context is needed

Starting the packaged executable directly from a normal PowerShell process is
not equivalent to activating the installed application. In testing, the direct
process exited before creating application state. Launching the executable from
inside the package context through `Invoke-CommandInDesktopPackage` works.

## Why the context menu is in "Show more options"

The Codex package already registers its own signed Windows 11 context-menu
handler. Ordinary `HKCU\Software\Classes\...\shell` verbs are shown in the
expanded classic menu on Windows 11. Leaving the package entry intact avoids
modifying signed application files. The project's two labeled verbs are placed
at the top of the classic menu and work for both a selected folder and folder
background.

## Tested behavior

The following behavior was verified on Windows 11 with Codex Desktop
`26.1218.6710.0`:

- A second desktop process can run while the normal desktop instance remains
  open.
- The second process accepts separate `CODEX_HOME` and Electron data paths.
- The isolated state area is initialized without DeepSeek credentials or
  authentication copied from the default profile.
- `--open-project` registers the chosen directory in the isolated profile.
- Both custom verbs appear at the top of the expanded folder context menu.
- The isolated process tree can use a local HTTP proxy while the default
  process remains direct.

The desktop runtime may change these internal behaviors in a future release.
