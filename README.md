# Quietdot

A desktop widget for macOS that controls Nothing and CMF headphones and earbuds with noise control. Switch between Quiet, Open and Off, check the battery and change the sound without picking up your phone.

Unofficial, by [Ryan Perera](https://ryanperera.blog). Not made, endorsed or supported by Nothing.

![The small and wide widgets, set to Quiet and to Open](docs/pictures/small-and-wide.png)

![The large widget, with ear detection on and off](docs/pictures/large.png)

*Pictures drawn by the app itself, with example battery levels.*

## Early test version

It works on my Mac with my Headphone (1). That is all I can promise so far. The other products below are built in but nobody has tried them with Quietdot yet, and the app says so when you connect one.

| | |
|---|---|
| **Tested** | One black Headphone (1), firmware 1.0.1.81, on one Apple silicon Mac |
| **Not tested yet** | Headphone (1) Pro and (a); Ear, Ear (1), (2), (3), (3a), (a) and (note); CMF Headphone Pro, Neckband Pro, Buds, Buds Neo, Buds Pro, Buds Pro 2, Buds 2, Buds 2 Plus and Buds 2a. Also macOS 14 and 15, Intel Macs, other Macs, other firmware and the other Headphone (1) colour |
| **Not supported** | Products without noise control: Ear (stick), Ear (open), CMF Clip Pro, CMF Speaker S and M. Also macOS 13 and older |

If you try it, please [tell me how it went](../../issues/new/choose), even if it didn't work. That helps most right now.

## What it does

- **Quiet, Open, Off.** Noise cancelling at the strength you last used, transparency, or neither.
- **Battery**, in every size. Earbuds show left and right, and the case in the large size.
- **Sound presets**, in the wide and large sizes. You see the ones your product has.
- **Ear detection** on or off, if your product has it, in the large size, the app window and the menu bar.
- Headphone (1) is shown with a photo. Other products get a simple drawing of the kind of product, not the exact model.
- It shows a change only after the headphones confirm it.

A small app has to stay open in the menu bar, because widgets can't use Bluetooth themselves.

## Install

You need a Mac with macOS 14 or newer. Apple silicon and Intel should both work, but only Apple silicon with a recent macOS has been tried.

1. [Download the latest Quietdot](../../releases/latest), choose the file that starts with `Quietdot` and ends in `.zip`, and unzip it. If it gives you trouble, [0.1.0](../../releases/tag/v0.1.0) is still there for Headphone (1) on an Apple silicon Mac with macOS 26 or newer.
2. Drag Quietdot into your Applications folder. Do this before you open it, or the widget may not show up.
3. Open Quietdot. macOS will say it was blocked. Choose Done, or OK on older versions. Don't choose to move it to the Trash.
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
- **Anything else:** choose Show log in Finder from the menu bar icon. The log says which Quietdot, macOS and kind of Mac you have, and what your headphones answered. It has no serial numbers, addresses or device names.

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
./scripts/snapshots.sh products.png --products   # draw each kind of product
./scripts/make-download.sh          # make the zip people download
./scripts/make-download.sh test1    # the same, named as a test version
```

## Credits and licence

Quietdot talks to the headphones through [swift-nothing-ear](https://github.com/bestK1ngArthur/swift-nothing-ear), which credits [ear (web)](https://earweb.bttl.xyz). This would not exist without their work. Our changes to the library are listed in [Vendor/CHANGES.md](Vendor/CHANGES.md).

If you want a menu bar app instead of a widget, look at [NothingBar](https://github.com/bestK1ngArthur/nothing-bar) by the same author.

Built by Ryan Perera with help from Claude Code.

[GPL-3.0](LICENSE). Nothing, CMF and their product names belong to Nothing Technology Limited and are used here only to say what this works with.
