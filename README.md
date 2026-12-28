<p align="center"><img src="docs/icon.png" width="128" alt="RealQuit icon"></p>

<h1 align="center">RealQuit</h1>

<p align="center">Make the red close button on macOS actually quit the app.</p>

On macOS, the red button closes a window but leaves the app running. RealQuit is a small menu bar app that turns a click on that button into a real Quit, the same as <kbd>⌘Q</kbd>.

It steps in *before* the window closes, so an app that restores its session after a quit, such as a browser, still has its windows and tabs to save.

## What it does

| You click the red button on… | Result |
|---|---|
| an app's last window | The app quits. It can still ask you to save changes. |
| one of several windows | Only that window closes. |
| any window, holding a modifier key such as <kbd>⌘</kbd> | Normal macOS behavior. |
| a Finder window, a dialog, or an excluded app | Normal macOS behavior. |

## Install

Requires macOS 14 or later.

1. Download `RealQuit.zip` from the repository's **Releases** page, unzip it, and move `RealQuit.app` to your Applications folder.
2. Open it. The app is not notarized by Apple, so macOS blocks a downloaded copy the first time. To allow it, go to **System Settings → Privacy & Security** and choose **Open Anyway**.
3. Turn on RealQuit in **System Settings → Privacy & Security → Accessibility**. The menu bar icon fills in when it is active.

### Restoring tabs in Firefox

Turn on **Settings → General → Open previous windows and tabs**. Private windows are never restored.

## Menu

- **Enabled**: turns RealQuit on or off.
- **Quit Even If Other Windows Are Open**: the red button always quits the whole app.
- **Never Quit [App]**: excludes the app that is currently in front.
- **Launch at Login**: starts RealQuit when you log in.

## Build from source

Requires the Xcode Command Line Tools.

```bash
./build.sh
```

This runs the tests and creates `build/RealQuit.app` for your Mac. For a universal app, use `ARCHS="arm64 x86_64" ./build.sh`.

To publish a release, update `CFBundleShortVersionString` in `Info.plist` and push a matching tag, such as `v1.2`. GitHub Actions builds the app and attaches it to the release.

## Troubleshooting

**The switch is on, but the icon stays hollow.** The app is signed without a developer certificate, so macOS treats every new version as a different app and keeps the permission for the old one. Quit RealQuit, clear the old permission, then open the app and allow it again:

```bash
tccutil reset Accessibility local.realquit
```

**See what it decided for each click:**

```bash
log stream --level info --predicate 'subsystem == "local.realquit"'
```

## How it works

RealQuit listens for left mouse clicks with an event tap, and uses the Accessibility API to check whether a click landed on a window's close button. If it did, RealQuit holds back the click and sends the app a normal quit request. If anything is uncertain, the click goes through untouched.

To count windows on other desktops it uses two private window server functions, because macOS has no public API for this. If they are missing, those windows are not counted.

RealQuit makes no network connections and collects no data. The log above stays on your Mac.

## License

[MIT](LICENSE)
