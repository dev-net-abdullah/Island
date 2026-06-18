# App icon assets

| File | Use |
|------|-----|
| `AppIcon.png` | Source for `Island.app` icon (1024×1024) |
| `AppIcon.icns` | Generated macOS icon bundle |
| `MenuBarIcon.png` | ♪ menu-bar status item |

Regenerate the `.icns` after changing the logo:

```bash
./scripts/build_icon.sh
```

Or just build the app — `build_app.sh` does this automatically.

The menu-bar image is loaded from the app bundle at runtime (`IslandAssets.menuBarIcon`).
