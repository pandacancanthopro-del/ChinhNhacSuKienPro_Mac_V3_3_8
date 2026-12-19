# V3.3.6 — Music Priority
- FX gain is capped independently using the saved music master and number of simultaneous effects. At music 70%, total FX gain is capped at 25%; at 100%, FX retains a 5% floor so it remains audible. This is a gain estimate, not a measured hardware peak guarantee.
- Music gain, MC, Fade, mute, license and bundle identifier are unchanged. Changing music level recalculates FX gain only in addition to the normal user volume command.
- Build using existing GitHub Actions workflow or build-macos.sh on macOS with Xcode. Source archive, not a compiled installer.
- Linux validation: Swift syntax parse and all existing Python checks passed. Native macOS build and real audio output not tested.
- Test with YouTube and local music at 70%, then trigger applause and overlapping effects from Mac and phone. Check music before/during/after; repeat at 100%, with MC and mute. If gain still drops despite unchanged player gain, inspect output device/amp limiter or Bluetooth profile.
