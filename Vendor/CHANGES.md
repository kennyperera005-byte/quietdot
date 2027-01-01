# Local changes to swift-nothing-ear

Copied from version 1.17.0 on 2026-12-26. GPL-3.0, licence kept in its folder.

1. After the headphones accept a noise mode change, read the mode back. Headphone (1) firmware 1.0.1.81 does not announce it.
2. Serial number and Bluetooth address are no longer readable in the Mac's system log.
3. No connection starts by itself when Bluetooth is ready. The app decides when.
4. Added `refreshStatus()`, which asks again for battery, noise mode and equalizer.
5. After the headphones accept an equalizer change, read the equalizer back.
6. Presets no longer turn advanced equalizer off first when it is already off.
7. Added `mayConnect`, asked before every connection, and `currentPeripheralIdentifier`.
8. Device names are no longer readable in the Mac's system log. People often put their own name there.
9. Added `BrokenDataTests`.
10. Added `onEarDetection`. After an ear detection change, and in `refreshStatus()`, the setting is read back.
11. An impossible number in a custom equalizer message is refused instead of crashing the app.
12. After a CMF listening mode change, read it back too. Not yet seen on a real CMF product.
