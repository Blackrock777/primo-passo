# iOS design skills for Claude: research (2026-12-08)

Goal: find the best open-source "skill" (an instruction pack for AI coding agents) that makes Claude design clean, native iOS UI.

## Candidates read in full (cloned and read, not executed)
| Repo | Stars | iOS-native? | Verdict |
|---|---|---|---|
| **twostraws/SwiftUI-Agent-Skill** (`swiftui-pro`, Paul Hudson / Hacking with Swift) | ~6.7k | Yes: SwiftUI, HIG, iOS 27, Xcode 27.1 | **Pick #1.** The best all-round rules: design constants, 44×44 tap targets, `ViewThatFits`, `ConcentricRectangle`, `bold()`, Dynamic Type, VoiceOver, Reduce Motion, iPhone Duo. Markdown only, MIT. |
| **heyparsadev/liquid-glass-skill** | ~20 | Yes: iOS 26/27 Liquid Glass | **Pick #2, for the "next level" look.** Decision tree (glass is only for controls floating above content), 22 anti-patterns, design tokens, measured contrast, iOS 27 toolbar/tab APIs, a linter. MIT. |
| AvdLee/SwiftUI-Agent-Skill (Antoine van der Lee) | ~4k | Yes | Strong #3: performance, Instruments traces, latest APIs. More engineering than visual design. MIT. |
| Dimillian/Skills (`swiftui-ui-patterns`, `swiftui-liquid-glass`) | ~4k | Yes | Good structure patterns (TabView, sheets, routing). MIT. |
| Leonxlnx/taste-skill | ~127k | **No: websites only** | Famous, but for web landing pages. Not for this app. |

## What the skills say about Primo Passo (audit by grep)
| Rule (source) | Primo Passo today | Action |
|---|---|---|
| Keep spacing, padding and radii in a shared constants enum (swiftui-pro design.md) | Colours are in `Theme`, but there are 56 hard-coded padding/spacing numbers | Add `Theme.Spacing` / `Theme.Radius` |
| Use `bold()`, not `.weight(.bold)`; avoid scattering semibold (design.md) | 9 bold + 30 semibold weights | Replace with `.bold()`; keep semibold only where it matters |
| Avoid `.caption2` (design.md) | 1 use | Change to `.caption` or `.footnote` |
| `RoundedRectangle` is continuous by default (design.md) | 10 redundant `style: .continuous` | Remove |
| Shapes near screen/sheet edges use `ConcentricRectangle` (design.md, liquid-glass) | 0 uses | Use for the story footer and full-width cards |
| Don't build custom bars; system chrome is already glass (liquid-glass #5, #20) | Story footer uses `.background(.bar)` | Move Back/Continue into a bottom toolbar or `safeAreaBar`, with `.buttonStyle(.glassProminent)` for Continue |
| Glass only for floating controls, never on content cards (liquid-glass #1) | No glass anywhere | Add glass to controls only; keep paper cards solid |
| Use `ContentUnavailableView` for empty states (design.md) | 2 uses | Also use for empty questions and appointments |
| No `onTapGesture`, `UIScreen`, `foregroundColor` (accessibility.md, design.md) | 0 uses ✅ | — |

## To install them yourself (Claude's own settings change was blocked, so you decide)
```bash
git clone --depth 1 https://github.com/twostraws/SwiftUI-Agent-Skill /tmp/sp && cp -R /tmp/sp/swiftui-pro ~/.claude/skills/
git clone --depth 1 https://github.com/heyparsadev/liquid-glass-skill /tmp/lg && cp -R /tmp/lg/skills/liquid-glass ~/.claude/skills/
```
Then ask Claude Code: "Use swiftui-pro and liquid-glass to restyle Primo Passo."
