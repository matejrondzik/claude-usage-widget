# Claude Usage Widget for macOS

A tiny macOS menu bar app + **Notification Center widget** that shows your live
[Claude](https://claude.ai) subscription usage — the 5-hour session window, the
weekly limit, and how long until each one resets.

- **Menu bar**: live session percentage at a glance; click it for detailed
  progress bars, reset countdowns and a manual refresh button.
- **Widget** (small + medium): session gauge / usage bars right in
  Notification Center. Colors shift green → orange → red as you approach a limit.
- No accounts, no API keys to paste anywhere — it reuses the OAuth token that
  **Claude Code** already stores in your keychain, the same way the `/usage`
  command does.

## Requirements

- macOS 14+ (developed and tested on macOS 26)
- Xcode (full install, not just Command Line Tools)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen` —
  the installer does this for you)
- [Claude Code](https://claude.com/claude-code) installed and logged in with a
  Claude subscription (Pro/Max) — that's where the OAuth token comes from

## Install

```sh
git clone https://github.com/matejrondzik/claude-usage-widget.git
cd claude-usage-widget
./install.sh
```

Then:

1. When macOS asks whether **ClaudeUsage** may access *"Claude Code-credentials"*
   in your keychain, click **Always Allow**.
2. Add the widget: click the clock in the menu bar (opens Notification Center)
   → scroll to the bottom → **Edit Widgets** → search for **Claude**.
3. Optional: add ClaudeUsage to *System Settings → General → Login Items* so it
   starts at login.

To remove everything: `./uninstall.sh`.

## How it works

```
Keychain ("Claude Code-credentials")
        │  read at every refresh (2 min)
        ▼
ClaudeUsage.app (menu bar, unsandboxed)
        │  GET https://api.anthropic.com/api/oauth/usage
        │  writes ~/Library/Application Support/ClaudeUsageWidget/usage.json
        │  calls WidgetCenter.reloadAllTimelines()
        ▼
ClaudeUsageWidget.appex (sandboxed, read-only)
        └─ renders the JSON snapshot in Notification Center
```

- The usage endpoint is the same one Claude Code's `/usage` uses. It requires
  three headers: `Authorization: Bearer <token>`,
  `anthropic-beta: oauth-2025-04-20` and `User-Agent: claude-code/x.y.z` —
  **without the User-Agent it returns persistent 429s**.
- The token is read fresh from the keychain on every refresh, so when Claude
  Code rotates it, the app picks up the new one automatically.
- Your token never leaves your machine except to `api.anthropic.com`.
- Everything is ad-hoc signed (`CODE_SIGN_IDENTITY=-`), so the build only runs
  on the Mac that built it. No Apple Developer account needed.

## Hard-won notes (a.k.a. why the install script is weird)

Getting a third-party widget to show up in the macOS widget gallery with an
ad-hoc signature took some log spelunking. If you're building something
similar, these are the traps:

1. **The widget extension must have the App Sandbox entitlement.** Without
   `com.apple.security.app-sandbox`, `chronod` (the widget daemon) silently
   drops it with `Ignoring restricted or unknown extension <bundle id>` —
   visible only in `log stream --predicate 'process == "chronod"'`. Since the
   sandboxed widget can't read arbitrary files, it gets a
   `temporary-exception.files.home-relative-path.read-only` entitlement for
   the snapshot directory, and resolves the *real* home directory via
   `getpwuid` (the standard APIs return the sandbox container path).
2. **Only one registered copy of the app may exist.** If the build-products
   copy and the /Applications copy are both registered with LaunchServices,
   they fight over the widget's `pluginUUID` and the widget flickers out of
   the gallery. `install.sh` unregisters the build copy with `lsregister -u`
   after installing.
3. The widget target is an **ExtensionKit** extension
   (`Contents/Extensions/`, `EXAppExtensionAttributes` →
   `EXExtensionPointIdentifier: com.apple.widgetkit-extension`), embedded via
   `$(EXTENSIONS_FOLDER_PATH)`.
4. After (re)installing, `killall chronod` makes the gallery pick up changes
   immediately.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| Widget not in the gallery | `killall chronod`, close and reopen the gallery. Make sure the app is running. |
| Widget says "Spusti appku Claude Usage" | The app isn't running or hasn't fetched yet — launch `/Applications/ClaudeUsage.app`. |
| Menu bar shows `–` and an error about credentials | Claude Code isn't logged in on this Mac, or you denied the keychain prompt — relaunch the app and click **Always Allow**. |
| `Token expiroval` error | Open Claude Code and run any prompt; it refreshes the OAuth token, the app picks it up on the next cycle. |
| HTTP 429 errors | Shouldn't happen (the app sends the required `User-Agent`), but back off — the endpoint is rate limited. |
| Keychain prompt reappears after rebuilding | Expected: the ad-hoc code signature changes on every build, so the keychain ACL no longer matches. |

## Project layout

```
project.yml        XcodeGen project definition (xcodegen generate → .xcodeproj)
App/               Menu bar app: keychain + API fetcher, SwiftUI menu UI
Widget/            WidgetKit extension (+ its sandbox entitlements)
Shared/            Snapshot model + shared JSON store used by both targets
install.sh         Build + install + LaunchServices/chronod registration
uninstall.sh       Remove the app and its data
```

## Disclaimer

This is an unofficial hobby project, not affiliated with Anthropic. It uses an
undocumented endpoint that Claude Code itself uses; it may break without
notice.

## License

[MIT](LICENSE)
