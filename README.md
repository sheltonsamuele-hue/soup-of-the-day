# Soup of the Day

A to-do app for iPhone that shows one task at a time. Finished tasks go into the pot.

It picks the next task by importance and deadline, learns how long things really take, and mixes in
your Apple Reminders. It estimates what fits in your day, warns you when something won't, and comes in
11 styles. Everything stays on the phone, with backup and restore in Settings.
See [PLAN.md](PLAN.md) for what's built and what's next.

## Siri

Say "Add a task in Soup", "What's next in Soup", "Start my task in Soup", "Finish my task in Soup",
"Skip my task in Soup" or "Take time off in Soup". The Shortcuts app has the same actions, and so does
the Action button on iPhones that have one.

## Install or renew

You need a Mac with macOS 14.5 or later, [Xcode](https://developer.apple.com/download/all/)
(16.2 is the newest for macOS 14), an iPhone with iOS 17 or later, and a cable.
In Terminal on the Mac:

```bash
curl -fLo xcode.sh https://raw.githubusercontent.com/sheltonsamuele-hue/soup-of-the-day/main/xcode.sh && bash xcode.sh
```

In Xcode, the first time only: add your Apple ID in Settings > Accounts, then choose your
team under Signing & Capabilities for both SoupOfTheDay and SoupWidget.
Choose your iPhone at the top and press Run.

Free installs stop opening after 7 days. Press Run again to renew.

`install.sh` installs with [xtool](https://github.com/xtool-org/xtool) instead. Apple has been
[refusing its sign-ins](https://github.com/xtool-org/xtool/issues/582) since January 1, 2027.

On the iPhone, the first time only:

1. If asked to trust the developer: Settings > General > VPN & Device Management.
2. Turn on Settings > Privacy & Security > Developer Mode, then restart.

## Build

GitHub Actions tests and builds every push to `main` and publishes the app as a release.
The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).
