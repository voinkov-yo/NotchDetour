# NotchDetour

**Safety update 0.1.1:** Version 0.1 could interfere with pointer movement after Accessibility approval. Quit it with Command-Q and revoke its Accessibility permission. This build removes the mouse event tap and cursor warping. Only optional window adjustment and the menu extra picker remain.

## Try it locally

On macOS 13+ with current Xcode Command Line Tools, run `sh build.sh`. The script builds for the current Mac, signs locally and runs geometry checks. Copy `build/NotchDetour.app` to Applications, open it and allow Accessibility in Privacy & Security. Restart if needed. Rebuilding may require renewing permission.

- Optional window protection moves the focused standard window down after dragging if its top overlaps the notch and it fits below. Full-screen and oversized windows are skipped.
- Use the tray button or Control–Option–Command–M from another app to list accessible menu extras. Some apps hide these controls or reject presses. This does not rearrange icons or guarantee visibility.
- Login startup is optional. Close the window to keep running, click the Dock icon to reopen, or press Command–Q to quit. Disable login startup before uninstalling.

The app checks key-down events for the shortcut. It reads accessible window geometry and menu item descriptions. No event logging or network requests. Physical cursor behavior and compatibility with individual apps need manual testing.

## По-русски

Запустите `sh build.sh`, перенесите приложение из build в «Программы» и разрешите ему универсальный доступ. В версии 0.1.1 управление курсором отключено из-за риска блокировки указателя в 0.1. Сдвиг окон и запуск при входе включаются отдельно. Список значков доступен по кнопке или сочетанию ⌃⌥⌘M из другого приложения. Утилита не меняет разрешение и не переставляет значки.
