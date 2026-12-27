<img src="docs/icon.png" width="96" alt="LahLah Elements icon">

# LahLah Elements

[![App Store](https://img.shields.io/badge/App%20Store-id6780266278-0D96F6?logo=apple)](https://apps.apple.com/app/id6780266278)
![Platform](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%2018%2B-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6-orange?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-3776AB)

The periodic table, alive. Spin atoms, heat the whole table until it melts, watch the elements being discovered,
and ask what any of them is used for. No account, no ads, and nothing leaves your device.

Version 2.0 replaces the earlier Fractal Wallpaper app under the same App Store listing.
There is also an [Android version](https://github.com/alfredang/lahlahelementsapp_android).

![iPhone screens: the table, gold, uses, a question and heat](docs/screenshots.png)

![iPad screens: the table and gold](docs/ipad.png)

## Features

- **Table**: all 118 elements, with five ways to colour them: families, uses, state at any temperature, trends and year of discovery
- **Element**: a 3D atom to turn, uses, properties, a melt-and-boil slider, history and safety
- **Ask**: questions in plain English
- **Quiz**: ten questions a round, with a fact after each answer
- **Siri, Shortcuts and Spotlight**: "Ask LahLah Elements about gold"
- iPhone and iPad layouts, light and dark

## How Ask works

`AnswerEngine` answers from the app's own data, with no model and no network. Figures, lists, comparisons and safety advice
are always shown exactly as it writes them. For explanations, devices with Apple Intelligence (iOS 26 or later) pass those
facts to the on-device model through the Foundation Models framework, and the model can look up more elements with a tool.
Other devices show the library's answer. Every answer says which of the two wrote it.

## Project layout

| Part | Where |
|---|---|
| Element data and look-ups | `LahLahElements/Models/`, `Resources/elements.json` |
| Answers, Apple Intelligence, Siri | `LahLahElements/Services/` |
| Table, atom and other screens | `LahLahElements/Views/` |
| Dataset builder and its sources | `scripts/build_elements.py`, `scripts/data/` |
| Icon and Play graphics | `scripts/icon/make_icon.swift` |

## Build and test

Needs Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
open LahLahElements.xcodeproj
xcodebuild -project LahLahElements.xcodeproj -scheme LahLahElements -destination 'id=<simulator UUID>' test
```

## Data

Measured properties come from the [PubChem periodic table](https://pubchem.ncbi.nlm.nih.gov/periodic-table/)
(U.S. National Library of Medicine, public domain). Atomic masses follow IUPAC. The descriptions, uses and facts were
written for this app. The app is not affiliated with either organisation.

Developed by [Tertiary Infotech Academy Pte Ltd](https://www.tertiaryinfotech.com).
[Privacy](https://www.tertiaryinfotech.com/privacy) · [Terms](https://www.tertiaryinfotech.com/terms)
