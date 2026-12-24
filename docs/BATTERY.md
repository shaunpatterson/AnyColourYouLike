# Heat and battery

What the app costs when nobody touches it, and what a stroke costs. Heat is among the main reasons people give for leaving other note apps, so the numbers are published, good or bad.

**Nothing here has been measured on an iPad yet.** The numbers below come from the whole app on a Mac (M4 Max, macOS 26.4, release build, December 24, 2026, while the machine was busy with other work). They show whether work grows with the board, not how long a battery lasts.

| Board | Doing nothing | Each stroke written |
|---|---|---|
| 50 items | 0.02% of one core | 8 ms |
| 5,000 items | 0.00% | 15 ms |
| 20,000 items | 0.02% | 27 ms |

- Processor time on all cores together, from the system's own count for the process. Graphics are not in it.
- "Each stroke" is 60 strokes, about three a second, and counts everything they set off: drawing, saving, the index and the library.
- `make quiet` measures it again.

## Why a stroke costs more on a large board

Each save writes the list of everything on the board. The first change is saved at once; what follows is saved together at the first pause of 0.8 seconds, and never later than 3 seconds. Leaving the app, closing the board and quitting save immediately. A crash can cost those 3 seconds.

## What runs when

- With a board open and nobody touching it: nothing. A countdown timer, a playing video, a recording and live sharing are the exceptions.
- Handwriting and pictures are read for searching only when something is searched for.
- Backup runs at most once a day, and sync after a pause.

## Measuring on an iPad

Nobody has done this yet. If you do, please open an issue with the result.

1. An iPad (A16) charged to 100%, unplugged, in Airplane Mode, at half brightness, 21 to 24 °C in the room, case off.
2. Open the same page of text to copy in the app being measured. Write with the Pencil for 60 minutes.
3. Note the battery level every 10 minutes, and whether the iPad feels warm.
4. Let it cool and charge, then do the same in Freeform and in Apple Notes. Do all three twice, in a different order.

The target is to need no more than a quarter above Apple Notes.
