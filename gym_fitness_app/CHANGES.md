# Changes in 1.1.0

## How to apply
1. Copy `lib/`, `pubspec.yaml` and this file over your project (keep a backup or commit first).
2. **Delete** these two files from your project, they were replaced:
   - `lib/theme/color_schemes.dart` (replaced by `lib/theme/app_theme.dart`)
   - `lib/widgets/settings_drawer.dart` (replaced by `lib/pages/settings_page.dart`)
3. Run `flutter pub get`, then `flutter run`.

Existing data is kept: the database upgrades itself from version 1 to 2 the first time the new app starts.

## Themes (from Offbeat Player)
- Theme mode: Follow system / Light / Dark / Pure black (AMOLED)
- 8 accent colors (Violet, Blue, Teal, Green, Orange, Red, Pink, Amber)
- "Use wallpaper colors" (Material You) on Android 12+
- Material 3, same color recipe as Offbeat's `Theme.kt`
- Settings moved from the side drawer to a full Settings page (gear icon on the main screen)
- Old setting is migrated: Cold → Teal, Warm → Orange, Max Contrast → Blue
- Hard-coded light-only colors (grey boxes, black54 text) replaced so dark mode is readable

## Exercise info page (new)
Open it from the exercise's menu (☰ → Information), or from the ⓘ button on an exercise card.
- Slider with any number of photos and videos (swipe, dots, "2 / 5" counter)
- Tap a photo for full screen (pinch to zoom); videos play inline, with a full-screen button
- Explanation text ("How to perform") under the slider, plus primary/secondary muscle chips
- Pencil icon = edit mode: add from gallery (several at once), take a photo, record a video,
  move items left/right, delete items, edit the text. Check icon saves.
- Files are copied into the app's own storage, so deleting them from the gallery won't break anything.
  Deleting an exercise also deletes its files.

## Workout routines (new, main menu → Routines)
- Create, rename and delete routines
- Add exercises from a searchable list grouped by muscle, drag to reorder, set target sets × reps
- Today's progress per exercise and for the whole routine
- "Start / Continue workout" opens the first unfinished exercise; the sets screen shows a
  banner with the routine, target and a **Next** button that moves on to the next exercise

## Bug fixes
- **Sets list sometimes missing after switching apps**: the list now reloads when the app returns to
  the foreground, keeps the last list on screen while reloading, shows an error with Retry instead of
  "No sets yet." if loading fails, and the database can no longer be opened twice at the same time.
  Pull down on the sets screen to reload manually.
- The 1-second timer on the sets screen kept running after leaving the screen (errors in the background). Fixed.
- Adding an exercise with an image (Muscles → +) never actually saved the image file. Fixed.
- Daily volume on the sets screen was calculated in kg but labelled with your unit; now converted.
- Typing a non-number in Set/Reps crashed; now shows a message.

## Small changes
- After saving a set, the set number goes up by one and the weight stays filled in.
- Weight accepts a comma as the decimal separator.
