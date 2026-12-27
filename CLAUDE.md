# LahLah Elements (iOS and iPadOS)

Interactive periodic table in SwiftUI. Pair of `../../Android/lahlahelementsapp`. No backend.

## Identity (never change)
- Bundle id `com.tertiaryinfotech.fractalapp`, App Store id 6780266278 (the old Fractal Wallpaper listing).
- Always write "LahLah Elements" (two capital Ls).

## Rules
- `LahLahElements.xcodeproj` is generated: edit `project.yml`, then `xcodegen generate`.
- `Resources/elements.json` is generated: edit `scripts/data/content.txt`, then `python3 scripts/build_elements.py`. It also writes the Android copy.
- `scripts/icon/make_icon.swift` writes the icons for both apps and the Play graphics.
- Numbers, lists, comparisons and safety advice come from `AnswerEngine` and are never rewritten by the model (`Answer.exact`).
  Android has a port of the engine and of `Tests/`: change both apps together.
- Everything Apple Intelligence sits behind `#available(iOS 26)` with the library as fallback. Deployment target is iOS 18.
- Colours only through `App/Theme.swift`. Text on ember is dark, never white. Default appearance is Light.

## Test and release
- Simulators: "LahLah Elements iPhone" and "LahLah Elements iPad", passed to xcodebuild as `id=<UUID>`.
- Debug launch hooks: `SIMCTL_CHILD_LLE_SCREEN=element:79|ask:<question>|quiz|more`, `SIMCTL_CHILD_LLE_MODE=uses|states|trends|timeline`.
- Release through the `asc-api-submit` skill. ASC values are in the gitignored `.env`; `ExportOptions.plist` signs by certificate SHA-1.
- Store screenshots go in the gitignored `screenshots/`; README images in `docs/`.
