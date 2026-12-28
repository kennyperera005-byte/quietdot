# Security and privacy

This is our own review from December 2026, not an outside audit.

## What Quietdot can reach
- **Bluetooth**, to talk to your headphones. It is the only device permission it asks for.
- **Nothing on the internet.** The app runs in Apple's sandbox without network permission.
- **Its own files only:** the last known headphone state, your last noise cancelling strength, and a small log.

## What it does to stay safe
- Controls only headphones that are paired with your Mac and in use for sound. To tell them apart it may briefly connect to a nearby pair with a matching or Nothing or CMF name. If the address isn't one of yours, it lets go and changes nothing.
- Keeps serial numbers, addresses and device names out of its log. The log stops at 256 KB, stays on your Mac and is readable only by you.
- Uses Apple's hardened runtime, which blocks injected code.
- Is tested with thousands of random and broken Bluetooth messages.

## Known limits
- The download is not signed with a paid Apple certificate or checked by Apple, so macOS blocks it until you allow it. Each release lists a SHA-256 code, so you can check that your file is the one I published.
- Another app already running on your Mac could send Quietdot a tap signal. The most it could do is change noise mode, sound preset or ear detection.
- If headphones don't share their address, only their name is checked. Headphone (1) does share it.

## Found a problem?
Please email hello@ryanperera.blog instead of opening a public issue.
