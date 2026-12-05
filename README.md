# Panther Dash (Godot)

The Android and web version of Panther Dash, ported from the iOS SpriteKit game in `MeLaSuda/panther-dash`.
Same art, sounds and tuning; no power-ups or Game Center.

Every push to `main` builds on GitHub Actions:

- a smoke test where the game plays itself (fails the build on any script error)
- screenshots from that run (pushed to the `ci-shots` branch)
- a web build (`web` artifact) and an Android debug APK (`android-apk` artifact)

Controls: hold the left side to fly, tap the right side to fire. On a computer: hold Space to fly, click to fire.
