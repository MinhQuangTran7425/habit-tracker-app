# Habit Tracker — Flutter Port

This folder contains a scaffolded Flutter app port of the Figma/Tailwind Habit Tracker UI from the parent repo. It's a starting point that aims to reproduce the layout, screens, and core interactions from the original design.

## Setup

Install Flutter SDK and run:

```bash
cd flutter_app
flutter pub get
flutter run -d chrome
```

## Notes
- Uses `provider` for simple state and `flutter_svg` to render embedded SVGs.
- Persistence uses `shared_preferences` for simplicity.
- The UI aims to match spacing, colors, shadows, and components from the Figma design.
