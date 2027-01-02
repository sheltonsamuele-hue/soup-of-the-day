# Plan

One task at a time, chosen for you, with a realistic view of what fits in your day.

## Status

1. **Install test**: passed on an iPhone XR (iOS 18.6.2) and an iPhone 12 mini (iOS 17.7).
2. **Core**: built. One-task screen, ranking, timing, putting off, repeating tasks, Apple Reminders, recipe book, widget, backup.
3. **Day planning**: built. Hours, calendar, block-outs, capacity, overload alerts, reminders, nudges, Time off, end-of-day review.
4. **Polish**: all 11 styles and their fonts are built. The Lock Screen widgets, widget and notification buttons, and Siri are too. Next: smart typing in the add form.

## Version 1

- One-task screen: Start, Done, Not now, I'm stuck, I have 15 min.
- Ranking by importance, deadline and age, with a short reason shown.
- After three skips, offer to shrink, reschedule or drop the task.
- Time study: Start and Done record real times, which improve each estimate. Times can be corrected.
- Work and personal hours, calendar events and block-outs decide how much fits.
- Overload alerts (morning, falling behind, adding a task, days ahead), with a drafted help request to a saved person. Never sent automatically.
- **Time off** button: silences everything (reminders, nudges, overload alerts) and removes that time from the forecast. Warns if a deadline no longer fits.
- Nudges only when the calendar has a gap that fits a task. Overload alerts are separate.
- Up to 12 reminder times a day, set by the user.
- Notifications with Start, Skip, Done and Stop buttons, which also appear on a paired Apple Watch. Skip brings the task back later today.
- Home Screen and Lock Screen widgets, with buttons.
- Quick add with Siri and the Action button.
- Smart typing: "Call Mom Friday 10 min".
- End-of-day review.
- Apple Reminders, both ways. Choose which lists to use. Their tasks join the ranking, and adding, editing or finishing one here changes it in Reminders.
  - Title, due date, priority and done are shared. Time estimates, skips and soup stay in this app.
  - Edits change only the fields that were touched. Nothing is deleted from Reminders without asking.
  - Apple does not let other apps read subtasks, tags or flags.
- Repeating tasks, full task list, recipe book, backup and restore.
- Style choice, 11 in all: Soup of the Day, Plain, Trail map, Night sky, Bold shapes, Greenhouse, Bookshelf, Coral reef, Record player, Handheld, Blueprint. `design/` holds a working web version, and the app draws from the same `design/styles.js`.

## After version 1

- Learn the best hours for each kind of task. This needs a few weeks of history.
- Weekly summary.
- Seasonal ingredients and decor.
- Errand mode: group by place. Optional, off by default in Settings.

## Design rules

- Nothing is lost for missing a day. No streaks.
- The character never speaks.
- Any day with at least one finished task must look complete. Never show a total, an empty meter or what was missed.
- The collection shows only what was done. Extra tasks beyond a full scene add a small "+1", never a reset.
- The kind of task decides the piece that is added, in every style with a scene.
- The same day looks the same every time. Different days should rarely repeat.
- Done, next and background must differ by shape, not only color.
- Tasks stay on the phone.
- The look and the collection (soups, or something else) are kept separate from the task logic, so styles can be swapped.

## Building notes

- Each style needs three drawings: full scene, Home Screen widget, and a simple one-color glyph for the Lock Screen and tinted widgets.
- Scenes are Swift drawing functions in `Shared/`, used by the app and the widget.
- iOS keeps at most 64 pending notifications. Budget: 12 reminders, 8 gap nudges (2 a day for 4 days), 4 overload alerts, 1 renewal warning.
- During time off, replace each affected daily reminder with weekly ones whose first date is after the break, so they resume without opening the app.
- Ship the original font files with their license text (SIL Open Font License).
- Test on the phone before building every style: a custom font, a tinted widget, a Lock Screen widget, and one full time-off cycle.

## Known limits

- Free installs need renewing every 7 days.
- Apps cannot run constantly in the background, so gap nudges are scheduled ahead and updated when the app refreshes.
- A standalone Watch app is not planned. xtool does not appear to support installing one.
