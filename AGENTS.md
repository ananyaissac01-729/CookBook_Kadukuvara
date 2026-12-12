# Kadukuvara (cookbook_app)

Flutter recipe app. Extracts recipes from images and URLs using AI.

## Stack
- Flutter, local storage via shared_preferences (key: recipes_v1)
- Images: Groq, meta-llama/llama-4-scout
- URLs (YouTube, Instagram, websites): Supadata, falling back in order:
  transcript, then description, then metadata
- Keys live in lib/config/api_keys.dart (gitignored)

## Conventions (keep these)
- Edits persist through _persistChanges()
- Checkbox state is sticky
- Recipe titles use the _storageTitle pattern
- Design: warm earth tones, Georgia font

## Goals
1. Improve the current app (tasks are given one at a time)
2. Ship a responsive web build so iOS users can use it

## Rules
- Never read, print, commit or edit lib/config/api_keys.dart
- Never put real API keys in code that ships to web. Web must call a
  backend proxy that holds the keys.
- Do not add packages without asking first
- Work on one task per branch; propose a plan before editing
- Run `flutter analyze` before finishing; fix anything you introduced
- Verify web changes with `flutter build web`
- Android is the test platform; I will test on a device myself
- Where a file changes heavily, output the complete file

## Commands
- flutter pub get
- flutter analyze
- flutter run -d chrome (web), flutter build web