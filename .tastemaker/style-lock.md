# Limits interface

## Scope and direction
Native macOS menu bar popover, 400 pt wide. Dashboard, settings, loading, empty and error states. Preserve existing authentication and visibility behavior. Compact panel only; no sidebar or separate main window.

Reference: user-supplied screenshots of Purge. Adopt warm graphite, restrained borders, grouped rows, strong numbers and a light capsule action. Keep Limits branding and SF Symbols. No reference images distributed. Colors selected by visual inspection; source image files were unavailable for deterministic extraction.

## Color contract
Role | Dark | Light
--- | --- | ---
Background | #171815 | #F5F5F0
Surface | #20211E | #FFFFFF
Raised | #2A2C26 | #EAECE3
Border / track | #363830 | #DDDFD5
Text / primary action | #EFEFE9 | #24261F
Secondary text | #A8ABA0 | #626659

Follow macOS appearance. Text on background/surface: dark 15.45/14.02, light 13.99/15.31. Secondary on background/surface: dark 7.64/6.93, light 5.39/5.89. Primary action uses inverse background color. Borders are decorative; percentages and labels carry all status information. Orange reserved for errors and remaining <=10%.

## Type and layout
System SF, including Cyrillic; no downloaded fonts. Header 24 semibold/bold, summary values 38 semibold with tabular figures, row title 12 semibold, detail 10–11. Panel inset 16, header inset 20, surface inset 16, section gap 18, surface radius 16, icon radius 9. Dashboard scroll height capped at 440 to fit laptop screens; indicators hidden, scrolling preserved. Summary first, grouped account list second, status footer fixed.

## Interaction
Native SwiftUI buttons, menus, switches and picker. Plain settings icon has no permanent background. Hover/pressed feedback is localized; no decorative entrances or number animations. Keyboard and VoiceOver labels retained. Summary uses equal-weight average percentages per matching period with counts, excluding hidden, errored and stale accounts. Different plans have different quotas; the UI explicitly labels this as an average.

## Assets and validation
Keep existing app icon. SF Symbols provide interface icons. README preview is a rendered native view with synthetic example.com accounts. No customer data or reference screenshots are published. Validate both appearances and overview calculations with Swift tests; inspect native snapshots before release.
