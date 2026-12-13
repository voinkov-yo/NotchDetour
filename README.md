# NotchDetour 0.2.0 — experimental

**Do not run 0.1.** A user reported loss of pointer control after granting Accessibility. Quit that version and revoke its permission. 0.1.1 removed the feature. This prototype restores detouring without intercepting mouse events. Hardware behavior remains unverified.

## Как это работает

Обход выключен при каждом запуске, в том числе после выдачи доступа. Первая проба длится 15 секунд. После её окончания обход можно включить до выхода. Удерживайте Option (⌥) для остановки. Если окно приложения активно, ⌘Q завершает работу. При изменении конфигурации дисплеев обход выключается.

Приложение опрашивает положение указателя и при необходимости сдвигает его вниз у выреза. При перетаскивании обход не работает. Защита окон включается отдельно. Меню по ⌃⌥⌘M показывает только доступные через macOS значки.

## Build and verify

macOS 13+ and recent Swift command line tools. Run `sh build.sh` to compile the simulator and locally signed app in build/. The build runs tests only. No installation or Accessibility grant is needed for tests.

Run the simulation under an additional macOS sandbox:

```sh
sandbox-exec -p '(version 1)(allow default)(deny network*)(deny file-write*)(deny mach-lookup)' build/sim
```

Simulation.swift drives the same Pointer.swift controller with synthetic positions, including feedback from corrections. It checks both directions, offset displays, stationary samples, downward escape, drag, cancellation, timeout, display removal and a rate cutoff. It does not test WindowServer timing or real hardware.

## Limits

The app samples at up to 120 Hz, so brief entry into the cutout is possible. It never suppresses mouse input. It can reposition the cursor with CGWarpMouseCursorPosition. The first run is limited to 15 seconds per session before continuous mode becomes available. Hold Option to stop. Optional focused-window adjustment skips oversized and full-screen windows. The tray picker checks a global keyboard shortcut and uses Accessibility to list and press supported menu extras. No network requests or input logs.
