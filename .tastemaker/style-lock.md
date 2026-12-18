# Limits interface

## Scope and direction
Native macOS menu bar popover, 400 pt wide. Dashboard, settings, loading, empty and error states. Preserve existing authentication and visibility behavior. Compact panel only; no sidebar or separate main window.

Reference: user-supplied screenshots of Purge. Keep restrained borders, grouped rows, strong numbers and a light capsule action. User subsequently requested strictly neutral grayscale, removing the reference's warm/green cast. Keep Limits branding and SF Symbols. No reference images distributed.

## Color contract
Role | Dark | Light
--- | --- | ---
Background | #171717 | #F5F5F5
Surface | #202020 | #FFFFFF
Raised | #2B2B2B | #EAEAEA
Border / track | #373737 | #DDDDDD
Text / primary action | #EFEFEF | #252525
Secondary text | #AAAAAA | #656565

Follow macOS appearance. All palette colors have equal RGB channels, verified by a regression test in both appearances. Primary action uses inverse background color. Borders are decorative; percentages and labels carry status information. No colored warnings: use symbols and text.

## Type and layout
System SF, including Cyrillic; no downloaded fonts. Header 24 semibold/bold, summary values 38 semibold with tabular figures, row title 12 semibold, detail 10–11. Panel inset 16, header inset 20, surface inset 16, section gap 18, surface radius 16, icon radius 9. Dashboard scroll height capped at 440 to fit laptop screens; indicators hidden, scrolling preserved. Summary first, grouped account list second, status footer fixed.

## Interaction
Native SwiftUI buttons, menus, switches and picker. Plain settings icon has no permanent background. Hover/pressed feedback is localized; no decorative entrances or number animations. Disable the refresh button's system focus effect and clear initial first responder when opening the popover. Keyboard actions and VoiceOver labels retained. Use scrollIndicators(.never) to override always-visible macOS scrollbars, with overflow regression coverage for dashboard and settings. Summary uses equal-weight average percentages per matching period with counts, excluding hidden, errored and stale accounts. Different plans have different quotas; the UI explicitly labels this as an average.

## Assets and validation
Keep existing app icon. SF Symbols provide interface icons. README preview is a rendered native view with synthetic example.com accounts. No customer data or reference screenshots are published. Validate both appearances and overview calculations with Swift tests; inspect native snapshots before release.
