# Soup of the Day

A to-do app for iPhone that shows one task at a time. Finished tasks go into the pot.

This is the **install test**: a small app that checks whether a widget, notifications,
Apple Reminders, calendar access and saved data all work on a free Apple ID.

## Install or renew

You need a Mac with macOS 14 or later, an iPhone with iOS 17 or later, and a cable.
In Terminal on the Mac:

```bash
curl -fsSLo soup.sh https://raw.githubusercontent.com/sheltonsamuele-hue/soup-of-the-day/main/install.sh && bash soup.sh
```

Free installs stop opening after 7 days. Run the same command to renew.
It uses [xtool](https://github.com/xtool-org/xtool) to sign the app with your Apple ID.

On the iPhone, the first time only:

1. If asked to trust the developer: Settings > General > VPN & Device Management.
2. Turn on Settings > Privacy & Security > Developer Mode, then restart.

## Build

GitHub Actions tests and builds every push to `main` and publishes the app as a release.
The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).
