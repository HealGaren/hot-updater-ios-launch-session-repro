# hot-updater: iOS launch waits for `nsurlsessiond` on the main thread

Reproduction for https://github.com/gronxb/hot-updater/issues/2151. The fix is https://github.com/gronxb/hot-updater/pull/2152.

**This reproduces the delayed first screen on a simulator, not the termination (`0x8badf00d`).** The simulator did not terminate the app, even after `nsurlsessiond` was paused for 25 seconds. The terminations in the issue were recorded on physical devices.

The React Native 0.88.0 template with `@hot-updater/react-native` 1.2.10 and nothing else. `SceneDelegate.bundleURL()` returns `HotUpdater.bundleURL()`. The app connects to no server.

The scripts pause (`SIGSTOP`) the `nsurlsessiond` of one iOS simulator, launch the app, and resume it (`SIGCONT`). They signal only the process that belongs to the simulator you name, not the Mac's own or another simulator's.

## Run

```sh
npm install
(cd ios && pod install)
scripts/build.sh                                   # out/original.app, out/fixed.app
xcrun simctl boot <UDID>
scripts/measure.py <UDID> --runs 10                # nsurlsessiond paused for 5 s
scripts/measure.py <UDID> --runs 10 --hold 0       # never paused
scripts/stack.sh <UDID>                            # main thread stack while paused
```

`--cases` picks what the app does for its bundle URL:

| Case | App | `bundleURL()` |
| --- | --- | --- |
| `original` | 1.2.10 | `HotUpdater.bundleURL()` |
| `fixed` | 1.2.10 with `patches/off-main-sessions.patch` | `HotUpdater.bundleURL()` |
| `embedded` | 1.2.10 | the app's own `main.jsbundle`, without Hot Updater |
| `background-session` | 1.2.10 | creates one background `URLSession`, without Hot Updater |
| `default-session` | 1.2.10 | creates one default `URLSession`, without Hot Updater |

## Results

Xcode 26.6, iOS 26.5 simulator (iPhone 17), Release build, 10 launches per case. Times are medians.

| Case | First screen while `nsurlsessiond` was paused | `bundleURL()` | Process start to first screen |
| --- | --- | --- | --- |
| `original` | 0 of 10 | 4,356 ms | 4,962 ms |
| `fixed` | 10 of 10 | 2 ms | 580 ms |
| `embedded` | 10 of 10 | 0 ms | 583 ms |

Never paused, `bundleURL()` takes 14 ms in `original` and 2.5 ms in `fixed`.

On a device, iOS terminates an app that does not draw its first screen in time ([`0x8badf00d`](https://developer.apple.com/documentation/xcode/addressing-watchdog-terminations)).
