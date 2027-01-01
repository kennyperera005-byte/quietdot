# Quietdot

A desktop widget for macOS that controls Nothing Headphone (1). Switch between Quiet, Open and Off, check the battery and change the sound without picking up your phone.

Unofficial, by [Ryan Perera](https://ryanperera.blog). Not made, endorsed or supported by Nothing.

![The small and wide widgets, set to Quiet and to Open](docs/pictures/small-and-wide.png)

![The large widget, with ear detection on and off](docs/pictures/large.png)

*Pictures drawn by the app itself, with example battery levels.*

## Early test version

It works on my Mac with my headphones. That is all I can promise so far.

| | |
|---|---|
| **Tested** | One black Headphone (1), firmware 1.0.1.81, on one Apple silicon Mac |
| **Not tested** | Other Macs, other firmware, or the white Headphone (1) |
| **Not in this version** | Other Nothing or CMF models, Intel Macs, and macOS 14 or 15 |

**Have another pair, an Intel Mac or macOS 14?** [Try the test version](../../releases/tag/v0.2.0-test1). It adds 18 more Nothing and CMF products with noise control. Nobody has tried them yet, so please tell me how it goes.

If you try it, please [tell me how it went](../../issues/new/choose), even if it didn't work. That helps most right now.

## What it does

- **Quiet, Open, Off.** Noise cancelling at the strength you last used, transparency, or neither.
- **Battery**, in every size.
- **Sound presets**, in the wide and large sizes.
- **Ear detection** on or off, in the large size, the app window and the menu bar.
- It shows a change only after the headphones confirm it.

A small app has to stay open in the menu bar, because widgets can't use Bluetooth themselves.

## Install

You need an Apple silicon Mac with macOS 26 or newer.

1. [Download the latest Quietdot](../../releases/latest), choose the file that starts with `Quietdot` and ends in `.zip`, and unzip it.
2. Drag Quietdot into your Applications folder. Do this before you open it, or the widget may not show up.
3. Open Quietdot. macOS will say it was blocked. Choose Done.
4. Open System Settings, then Privacy & Security. Scroll down to the message about Quietdot and choose Open Anyway. You may need your password.
5. Allow Bluetooth when macOS asks.
6. Right-click your desktop, choose Edit Widgets, and search for Quietdot.

**Why macOS blocks it:** Apple checks apps from developers who pay for its yearly membership. I don't yet, so Apple hasn't checked this one. Only choose Open Anyway if you downloaded it from this page and you're comfortable with that. If you aren't, you can read the code and build it yourself.

After an update, macOS may ask you to allow Quietdot and Bluetooth again.

## Build it yourself

You also need [Xcode](https://apps.apple.com/app/xcode/id497799835) (free, but a big download) and an Apple account (free is fine).

1. Open Xcode once and let it finish setting up.
2. In Xcode, open Settings, then Accounts, and add your Apple account. Choose Manage Certificates, press +, and pick Apple Development.
3. On this page, choose Code, then Download ZIP, and unzip it.
4. Open Terminal, type `cd ` with a space after it, drag the unzipped folder into the window, and press Return.
5. Run:

```bash
./scripts/install.sh
```

6. macOS may ask to use your signing key, and later to allow Bluetooth. Quietdot needs both.
7. Right-click your desktop, choose Edit Widgets, and search for Quietdot.

Please don't pass on the app you built. Its signature can include your name or email. Share this page instead.

## If something isn't working

- **Not connected:** connect the headphones in Bluetooth settings and choose them as the Mac's sound output first.
- **Can't connect:** close Nothing X on your phone and any ear (web) page. The headphones may only accept one controlling app at a time.
- **No widget in the list:** check that Quietdot is in an Applications folder, open it from there, then look again.
- **Anything else:** choose Show log in Finder from the menu bar icon. The log has no serial numbers, addresses or device names.

## Known issue

After a force quit, the widget shows old information until you tap it.

## Remove it

Turn off Open at login in the app if you used it, quit Quietdot, remove the widget, and move Quietdot to the Trash. If you built it yourself, it's in the Applications folder inside your home folder.

## Privacy

No account, no tracking and no internet access: macOS blocks the app from going online. It only controls headphones that are paired with your Mac and in use for sound. To find them, it may briefly connect to a nearby Nothing or CMF pair, check its address and let go. More in [SECURITY.md](SECURITY.md).

## For developers

```bash
swift test                          # automatic tests
./scripts/install.sh --build-only   # build without installing
./scripts/snapshots.sh states.png   # draw every widget state
./scripts/make-download.sh          # make the zip people download
```

## Credits and licence

Quietdot talks to the headphones through [swift-nothing-ear](https://github.com/bestK1ngArthur/swift-nothing-ear), which credits [ear (web)](https://earweb.bttl.xyz). This would not exist without their work. Our changes to the library are listed in [Vendor/CHANGES.md](Vendor/CHANGES.md).

If you want a menu bar app instead of a widget, look at [NothingBar](https://github.com/bestK1ngArthur/nothing-bar) by the same author.

Built by Ryan Perera with help from Claude Code.

[GPL-3.0](LICENSE). Nothing and Headphone (1) are names of Nothing Technology Limited, used here only to say what this works with.
