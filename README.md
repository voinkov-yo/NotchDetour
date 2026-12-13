# NotchDetour

Experimental macOS cursor detour for MacBooks with a camera cutout. The app preserves display resolution and reads the cutout geometry from AppKit. Controls are in Russian.

## Try it locally

On macOS 13+ with current Xcode Command Line Tools, run `sh build.sh`. The script builds for the current Mac, signs locally and runs geometry checks. Copy `build/NotchDetour.app` to Applications, open it and allow Accessibility in Privacy & Security. Restart if needed. Rebuilding may require renewing permission.

- Move horizontally across the camera area. The pointer should slide below the cutout and return to its previous height. Test in both directions. Dragging is also affected.
- Optional window protection moves the focused standard window down after dragging if its top overlaps the notch and it fits below. Full-screen and oversized windows are skipped.
- Use the tray button or Control–Option–Command–M from another app to list accessible menu extras. Some apps hide these controls or reject presses. This does not rearrange icons or guarantee visibility.
- Login startup is optional. Close the window to keep running, click the Dock icon to reopen, or press Command–Q to quit. Disable login startup before uninstalling.

The app monitors pointer motion and checks key-down events for the shortcut. It reads accessible window geometry and menu item descriptions. No event logging or network requests. Physical cursor behavior and compatibility with individual apps need manual testing.

## По-русски

Запустите `sh build.sh`, перенесите приложение из build в «Программы» и разрешите ему универсальный доступ. Для проверки проведите курсор вдоль верхнего края в обе стороны. Сдвиг окон и запуск при входе включаются отдельно. Список значков доступен по кнопке или сочетанию ⌃⌥⌘M из другого приложения. Утилита не меняет разрешение и не переставляет значки.
