# What to try on a real iPad

Everything here either cannot run in the simulator or has only been tried with synthetic input.

## Handwriting Gym

Library Options → Handwriting Gym. This has only been tried with made-up writing, so real writing matters most here.

- Do a 10-phrase round. Does it keep the words apart, or ask for more space when there was plenty?
- Write a sentence with the words you practised, and mark it. Is the second round better than the first?
- Look at "without your samples" and "with them" afterwards, then try Convert to Text on a board.
- Select a paragraph you wrote and choose Neaten Handwriting…. Which strength still looks like your hand?
- Joined-up writing: words must have a gap between them, but letters may join.

## Apple Pencil
- Draw with each ink; check pressure, tilt and latency.
- Keep a pen on the strip at the left, change color and width in the palette, then touch the kept pen: palette and next stroke should both be the kept pen.
- Draw and hold: line, arrow, rectangle, ellipse, triangle, diamond, star.
- Scratch out some ink. Then write "mmm", "www" and "z": nothing should be erased.
- Write a few words, select them, Format → Convert to Text. Write "12 × 4 =" and Solve Sum.
- Ruler from the tool picker; see also the next section.

- With Select chosen: write with the Pencil, tap a note to select it, drag its handles and rotate it, double-tap it to edit. While writing on a note, dot an "i", add a full stop and write "ö": each should leave dots. Then start a line on the note with a bullet dot and write straight on: the dot should stay. A tap more than 1.5 seconds before or after writing, away from it, or held should select. A finger should still select, move and pinch.
- Format → Always Draw with Apple Pencil off: the Pencil should then select like a finger.
- Double-tap and squeeze with each choice in Settings → Apple Pencil. Neither should ever change the board. Check that the tool does not change twice while the pen palette is showing.

## Writing on sticky notes
- Put 20 notes on a board, write a few words on each at your normal speed, and drag them all somewhere else: every word should come along. Letters may hang over the edge a little.
- Draw arrows past the notes, from one note to another, and a circle round one. Move the notes: the arrows and the circle must stay.
- Tap some writing: its note is selected. Tap it again: the writing is, alone. Try it with a finger and with the Pencil. Is it clear what is selected?
- Drag the writing off the note, and move the note. Drop it on another note, which is outlined before you let go, and move that.
- Make the note larger and smaller by each corner, and turn it. The writing keeps its size and its distance from the corner at the top left.
- Rub out a word on a note, undo, and lay another note over it: the other note should hide the writing too.
- A board from before this version: move a note, and its writing stays. Select both, choose Format → Arrange → Attach to Note, and move it again. Detach from Note frees it.
- Share a board live. One person writes on a note without stopping while the other drags it around: on both devices the writing should end up on the note.
- Find a word written on a note, and look for it in the outline: both should lead to the note. With VoiceOver, the note should say it.

## A hand on the screen
None of this has met a real hand. The numbers that decide are guesses, all in `TouchLimits` in `Sources/AnyColourCore/TouchGuard.swift`. Note what went wrong and whether it was too eager or too cautious.

- Choose Draw, turn Draw with Finger off, and write a paragraph with your hand resting on the glass. The board must not move, and no stroke may be missing or cut short. Try the hand first, the Pencil first, lifting the hand between words, and resting it for ten seconds before you write.
- Do the same with Select chosen, on top of a note: the hand must not move or select it. Dot some "i"s and "ö"s.
- Turn Draw with Finger on and do it again, writing fast. Does the hand leave marks, and is every stroke of the Pencil kept?
- Rest your hand on fresh ink for a few seconds, on iPadOS 27 too: no menu ("Select All, Insert Space") may open. Open the ruler from the pen palette and turn it with two fingers: it must still work.
- Draw and hold for a shape with your hand down, then write quickly: only the held stroke becomes a shape.
- Rest one hand and pinch with the other. Then pinch while the Pencil is drawing: the board waits until you lift it.
- The first time you use the Pencil, Format → Scroll with One Finger turns itself off. Turn it on again: it stays on.
- With a new installation, Draw with Finger starts as Settings → Apple Pencil → Only Draw with Apple Pencil says.
- Tap with two fingers to undo and with three to redo, with each tool. Then pinch 50 times and scroll 50 times with two fingers: nothing may be undone. A note says what was undone; try it with the change out of view.
- Swipe and pinch with three fingers on the canvas: the system's undo, copy and paste must not appear. In a text box they should.
- Format → Writing Hand → Left: the favorite pens, map, zoom and timer go to the right, and the bar beside a selection reaches to the right. Nothing should be under your hand. Try it with a left-handed writer, and one who hooks the hand above the line.
- Scroll and pinch with a trackpad, and scroll with a mouse wheel.

## Make Room
- Write six lines of working on a page. Choose Make Room, press between the third and fourth line and hold: the lines that will move should be marked. Is it clear which? Drag down, write in the room, then drag up to close what is left.
- Do the same with the Pencil, with a finger, and with your hand resting on the glass. Two fingers should still scroll, and two taps undo the whole drag.
- Go on dragging down: it should stop at the bottom of the page, and the bar should say so. The next page must not move.
- Start beside the pages instead: whole pages should move.
- Drag sideways: things to the right should move. Go back to where you began, without lifting, and drag down instead.
- On a board with notes joined by arrows, a group, a frame, a locked note and a knowledge map, press through the middle of each. Nothing should be torn apart, and what is locked has a broken outline.
- With a keyboard: select a note, press M, then Shift-Down and Shift-Up. The arrows alone should move the line from thing to thing, and Left or Right turn it. Return or Escape ends it.
- VoiceOver: select a note, choose Make Room with Find a Tool, and find the bar. It should say what is next to the line and how much will move. Swipe up or down on it, then use More Room and Less Room.
- With 5,000 items: does the drag keep up with your finger?

## Set square, protractor and compass
- More → Geometry Tools → Set Square 45°. Draw along each edge with the Pencil. While you draw, the line follows your hand; when you lift, it should jump onto the edge and end where the edge does. Is the jump disturbing? Is it clear how near you must begin?
- Write words right under an edge, and put short marks and dots beside it: all of them must stay as you wrote them. Then write across the middle of the tool.
- Move the tool with one finger and turn it with two, with Draw, Select and Erase chosen, with Draw with Finger on and off. The board must stay where it is, no ink may appear, and the pen palette must stay open. It should catch at every 15°, and show the angle.
- Rest your hand on the tool while you draw along it: it must not move.
- Protractor: drag the arm to 60° and draw along it, then along the curve. Pinch the board to its smallest and largest: the degrees should be as easy to read as before.
- Compass: drag the outer handle to open it, and the one with the pen to draw, with a finger and with the Pencil. Draw an arc, go back a little, then go all the way round. One undo should take it away. Try a marker and a fountain pen.
- Set the units to millimeters at full size, type a radius of 50, draw a circle and print the board: measure it with a real ruler. Do it again at 1:50 with 2.5 m.
- With a trackpad on iPad, move and turn each tool. Lay one over a checklist and a web page card: neither should answer.
- VoiceOver: find the bar at the bottom. It should say the tool, its angle or radius. Swipe up and down on it, use its Move actions, type an angle, and draw a circle with Draw Circle.

## Pictures with a scale
- Add a screenshot of a map that has a scale bar of its own, select it, and choose More → Set Scale of Picture…. Drag the two points to the ends of that bar, with a finger and with the Pencil. Pinch in to put them down exactly: can you see what is under them, and does the board stay where it is while you drag a point?
- Type the distance with the keyboard on screen: Cancel and Done must stay in sight, also in Split View at a third of the screen. Try `1.5 km`, `800 m` and `2 mi`.
- Draw a line between two places whose distance you know and turn on Show Length. Then stretch, crop, turn and flip the map: draw the line again each time, and it should say the same.
- Scale Bar → Bottom Left: it should be as long as the one on the map says. Print the board, and export it as PDF and as a web page: the bar should be there.
- Do the same with a floor plan from a PDF, in meters and in feet and inches.
- Send the board to another iPad, and sync it: the scale should come along.
- VoiceOver: find the bar at the top, move each point with its actions, type a distance, and choose Done.
- Dark Mode, and a board with a dark color: are the marks easy to read?

## Knowledge maps
- Insert → Knowledge Map…: type `Ann`, tap the arrow button, type `Ben, Cy`. Is the preview in sight above the keyboard, and is what is wrong said where you look?
- Rebuild the picture of a map you know from typed facts, with a clock running. Under a minute for 15 nodes?
- On the board tap a node. Drag the plus beside it to empty board: a new node should follow your finger and then wait for its name. Return should lead to the words of its line, and Return again back to the new node. Is the plus easy to hit, and clear of the handles that resize?
- Drag the plus to another node: a line, ready for its words. Do it twice between the same two: the lines should not touch.
- With a keyboard: Option-Command-Right Arrow adds a node, Tab goes from its name to its line.
- Select one node, open the map menu in the bar beside it, and choose each theme, in light and in Dark Mode.
- Lock two nodes, choose Arrange Nodes: they stay, and the rest goes round them.
- Edit as Text…: rename a node, add a fact, delete one. Everything else should stay where it was. Undo once.
- With VoiceOver, a node should say what it leads to.

## New boards
- Show New Board to five people who have never seen the app. Say nothing. Do four of them choose something within ten seconds, and can they say what they would use it for?
- Choose Trip. Move one of the notes, write on another by hand, then tap Clear Examples: those two should stay and the other examples go. Undo: they should come back, and so should the question.
- Tap a note to write on it: the question should make room for the keyboard and return afterwards.
- With a hardware keyboard, Command-N should make a blank board at once. Tap New Board and press Return: the same. Tap it again and press Escape: the sheet should close. If only Return fails, that is our bug.
- Turn on Always Start Blank: New Board should no longer ask. Library Options → New Board from Template… should still open the sheet, where it can be turned off.
- Turn on Dark Mode with the sheet open: the pictures should turn dark. At the largest text size there should be a list without pictures, and nothing cut off.
- In a narrow window, look at the question at the bottom: both buttons should fit, and it should not hide the examples.
- VoiceOver: each choice should be read with its name and its words, and the board should say that there are examples. After All Templates, it should go on at More Templates.

## Large text and small windows
- Settings → Accessibility → Larger Text at its largest: nothing in the inspector, tool strip or selection bar should be cut off.
- Portrait, half and a third of the screen: every tool should be on the strip or in one of its menus.

## Camera and files
- Insert → Scan Documents, and Take Photo. A portrait photo should stand upright.
- Remove Background on a real photo.
- Drag an image from Photos or Safari onto the canvas; paste text copied in another app. iPadOS should ask first; with Allow Paste, the text must arrive. The iPadOS 27.3 simulator cannot ask.

- Files → an image, PDF or `.excalidraw` file → Share → Any Colour You Like. It should land on the open board.
- Copy a few rows and columns in Numbers, in Excel and in Google Sheets, one cell with a line break in it, then More → Paste as Sticky Notes: one note for each row, selected, and one undo should take them all away. Then a bulleted and a numbered list from Notes, Pages and Word: the marks should be gone. Plain Paste should still make a single note.
- Copy a photo and open More: Paste as Sticky Notes should be dimmed. Copy words in an app beside this one, in Split View and in a window of its own, and open More again: it should not be.
- Files → a `.csv` from Miro or Excel → Share → Any Colour You Like, and drag one from Files onto the canvas: a note for each row. Insert → Attach File… should still keep it as a file.
- Play a video on its card, then pan and zoom. Scrub with a finger, and try sound with the silent switch on.

## Passages in a PDF
- Insert a page of a paper, select it and tap Select Text on the bar beside it. Drag over a sentence with a finger, then with the Pencil: whole words should be picked, the page must stay put and nothing may be drawn. Pull either blue knob to pick more or less. Two fingers should still scroll and pinch.
- Try a page in two columns, one with footnotes, and one in a language written without spaces.
- Highlight, then Make Note. Move, turn, resize and crop the page, scroll far away, tap the note and choose Go to Source: the words should be in view, marked orange for a moment.
- Highlight the same words again to take the highlight off. Move the page: its highlights should come along.
- Delete the page: the note should no longer offer Go to Source. Add the same page of the same file again: it should.
- Cover a word on the page and select the line: the word must show as "…", also in what you copy.
- In Reading View, tap Select Text at the top: only Copy should be offered. Tap a note made from a passage: the board should go to its words.
- VoiceOver: the page and the note should have Select Text and Go to Source among their actions. While selecting, swipe up and down on Selected Text to pick more or fewer words.
- With a hardware keyboard, while selecting: arrows go from word to word and line to line, with Shift they pick more, Command-C copies and Escape ends it.

## Text
- Double-tap a note and type at different zoom levels: the text should not jump when you finish. Format one word, use the formatting bar, and add a checklist.
- Tick a checklist box with a finger and with the Pencil, without opening the note.

## Dates and To Do
- Type a checklist on a note, open List in the formatting bar and choose Due Tomorrow on one line. The date should be beside the words, or under them if the line is full, and should not move when you tap Done.
- Hold a finger on a checklist box: a menu should open and the box must not be ticked when you lift it. Try it with the Pencil, with a trackpad's second click, and with Draw chosen, when no menu should open.
- Choose Due Date… → a day and a time, then Library → To Do. Tick the line there and look at the board; undo on the board and look at the list.
- Tap a line of the list with its board closed, and with another board open. The library should get out of the way.
- In portrait, with a board open, use Find a Tool → To Do: the list should slide in over the board.
- Turn on Reminders: the system asks once. Set a line due in two minutes, lock the iPad and wait. Tap the notification: the board should open at the line. Try it with the app closed altogether.
- Tick a line before it is due, or lock its board with a password: no notification may come.
- Refuse notifications in Settings: To Do should say so and offer to open Settings.
- Set a reminder for a time, then change the time zone in Settings and do not open the app: it should come at that time on the new clock.
- Leave To Do open over midnight: what was due today should move to Overdue.
- With another language and region, and a 24-hour clock: dates on the board, Insert Date and Insert Time should be written that way.
- VoiceOver on a checklist: a line should be read with its date, and "Choose due date of …" should be among the actions.
## Outline, keyboard and VoiceOver
Only the Mac has been tested, by a program that presses keys. What decides is whether people who depend on this can use it: ask one VoiceOver user and one Switch Control or Voice Control user to do the first step.

- Tap the Outline button. Make three frames with ten notes and four arrows, then put them in another order, without touching the canvas. Undo each step.
- Rotate to portrait and make the window narrow: the outline becomes a sheet, and the canvas behind it can still be moved.
- Tap a row far away: the board scrolls to it. Collapse a frame, then tap a note in it on the canvas: the frame opens and the row is marked.
- With a hardware keyboard, on the canvas: arrows go from item to item, Option-arrow and Shift-arrow nudge, Return edits, Escape or Done gives the keys back to the board, J follows an arrow and Shift-J goes back. Hold Command to see the rest. Check that the arrows still move the cursor in every text field, and the row in the outline.
- The same with Full Keyboard Access on.

## Your own keyboard shortcuts
- With a hardware keyboard, More → Keyboard Shortcuts…, choose Duplicate and press Command-J. Close the sheet, hold Command and look for it in the list, then use it. Command-D should do nothing. Quit the app and open it again: Command-J should still work.
- Press Command-Z for it: the sheet should say that Undo has it, and nothing on the board may change. Press Command-Shift-= for Duplicate: Zoom In has that.
- While the sheet waits for keys, press Command-B, Command-F and Command-N: nothing may happen but a message. Command-H still goes to the Home Screen.
- Give Duplicate a bare letter. Type that letter in a note, in Find, in the name of a frame, in the search field of the library, in an alert that asks for a name, and in a field of a live web page: it should be written every time. On the canvas it should duplicate.
- Give Follow Line another letter: J should no longer follow on the canvas.
- Give something in the Pen menu a key, such as Eraser: Part of a Stroke, and use it.
- Detach the keyboard with the sheet open: it should say that there is none. Attach it again: the message should go.
- On a keyboard that is not American, choose keys with Shift and a sign, and check that they work and are shown as pressed.
- VoiceOver: each row should say the command and its keys in words, "Command J"; what is refused should be read out. Tab should lead from the row to Remove and Use Default. The same with Full Keyboard Access on.
- VoiceOver: a note says where its lines lead, and its actions include "Go to …". Turn the rotor to Frames, then to Lines, and swipe up and down; also to a frame that is out of sight. In the outline, rows say whether they are expanded, and have the actions Move Earlier, Move to Frame and Connect to.
- Voice Control: "Tap Add Note", "Tap Connect to", then the name of a note.
- Write a few words by hand, open the outline and wait: the row should say them. Export Outline as Markdown and open it in another app.

## Tables and lines
- Drag a picture onto a table cell with a finger, then with the Pencil: the cell is outlined before you let go, and grows to fit.
- Tap a cell, then change its color in Format. Tap another: the controls should follow.
- Drag a line from a note to empty canvas and pick a shape from the list.

## Sync
- Library Options → Sync…, choose the same iCloud Drive folder on two devices. Edit one board on both while offline, then reconnect: both edits should be there.
- Try it again after restarting an iPad, and with Low Data Mode on.

## Eraser and pasted ink
- Tap Erase, then tap it again: its settings should open. Choose Part of a Stroke and rub out one letter of a joined word with the Pencil, then with a finger. The rest must not change, not even at the cut.
- With Highlighter Only, rub over highlighted writing: only the yellow should go.
- Copy some handwriting in Notes, and in Freeform, and paste it here: it should be ink that the eraser and the lasso can work on, in the same colors.

## Covers
- Write an answer by hand and circle it, choose Cover, and touch the cover with a finger, then with the Pencil: it should open, and a second touch should close it. Neither should leave a mark.
- Double-tap a cover: it should be selected, so that it can be moved or deleted.
- Covers: Reveal Next, with a keyboard, down a page of ten answers: the order should be the one you would read in.
- Export the page as PDF with an answer covered, choose to keep it covered, and search the file for the answer in Preview: it must not be found.

## Graphs
- Insert → Graph…: type `y = sin(x)/x`, then add `y = 1/x`. The preview should follow every letter, and the keyboard must not hide the field you type in. Is it easy to find `^` and `|` on the iPad's keyboard?
- Type `y = mx`: it should say what is wrong, and Add should be gray until it is put right.
- Turn Automatic x Range off and type `-2pi` and `2pi`.
- Double-tap the graph on the board with a finger, then with the Pencil: the formulas should open. Change one, tap Done, and undo.
- Pinch in as far as it goes on a curve: it should stay a sharp line. Resize the graph: the numbers should stay the same size and get more or fewer.
- Write `y = 2x + 1` by hand, select it, Format → Graph It. Try `x²` and a fraction too: how much has to be put right?
- Turn on Dark Mode: the card should turn dark, with every curve easy to see.
- VoiceOver: the graph should be read with its formulas and ranges, and have Edit Graph among its actions.

## Sequence diagrams
- Insert → Sequence Diagram…: type `Browser, Server`, Return, then `Log in`, Return, `Welcome`, Return. That should be a request and a reply, with nothing chosen from a menu. Is it clear without help what to do next?
- On an iPad, drag a step by its handle past another, into a block and out of it. The end of a block can be dragged too, to take in more steps. Type with the keyboard on screen: the line you type in must stay in sight.
- With a keyboard, Option-Command with the up and down arrows moves the step you are typing in.
- Block → If: add a step, Add “Otherwise”, another step, then Go On After It.
- In Split View at a third of the screen, Steps and Text take turns, and words go below their arrow. Nothing should be cut off.
- Type nonsense in a line of the text: it should say which line and what to do, and Add should be gray.
- Add the diagram, move one note, color one arrow, then double-tap the diagram: the builder says what you did by hand. Add a step at the top and tap Done: your changes should still be there. Open it again and choose Put Everything Back in Place.
- Put a sticky note beside an arrow in the diagram, and add a step above it: the note should go along.
- Ask a chatbot for a Mermaid sequence diagram and paste it. Copy As → Mermaid, and paste that at mermaid.live.
- VoiceOver: an arrow should be read with who says it to whom, and have Edit Sequence Diagram among its actions. In the builder, Move Up and Move Down should be among the actions of a step.
- Turn on Dark Mode, and try each of the Colors.

## Pages and printing
- Insert → New Page → A4 (or Letter, whichever your printer holds). Put a line on it whose length the inspector gives as 100 mm, print it, and measure: 100 mm, give or take one.
- Print the same page with the other paper chosen in the panel of the system: nothing may be cut off.
- Print a board as a poster of four sheets, cut along the marks and lay the sheets over each other: lines should go on without a step.
- Turn the page in Dark Mode: its lines should be easy to see, and not in the way of what you write.

## My Shapes
- Group a few shapes with an arrow between them and some handwriting, then Shapes → Save to My Shapes…, and give it a name. On another board, open the Shape Library and touch it: it should be in the middle of the view, selected, and the arrow should follow when you move one of the shapes. One undo should take it away.
- Touch the name under a shape: Rename, Export and Delete. Hold the picture for the same. In Dark Mode the pictures stay on white.
- Try to save a PDF page, a video, a large photo, and something on a locked board: each should say why it cannot be kept.
- Two devices with the same sync folder: add a different shape on each while offline, then reconnect: both should have both. Delete one while the other device is offline: it should not come back.
- Export All My Shapes…, send the file to another person with AirDrop, and open it there: the shapes should be in their My Shapes, and opening it again should add nothing.
- Find a Tool, and type the name of a shape.
- VoiceOver: a shape says its name, and "Options for …" comes after it.

## Where your boards are
- With three boards and no backup, the library should suggest a folder once. Not Now should hide it for a month.
- Choose Folder there, and pick one in iCloud Drive: a backup should be made at once, and the line at the foot of the library should say when.
- Do the same with a folder on a USB drive, pull the drive out, and tap the line, then Back Up Now: it should say that the drive is not connected, and still say so after the app is restarted. Try a full drive, and a folder on a server with Wi-Fi off.
- Choose a folder in On My iPad: the page should say that the copy could be lost along with the iPad.
- In Airplane Mode, sync with a folder in iCloud Drive that another device has just changed: the line should say how many files it waits for.
- Lock a board: the line should count it as only on this iPad.
- Library Options → Sync…, and choose a folder that another device already uses: before anything happens it should say how many boards are in it. Stop syncing, delete a board on the other device, and start again: no board should go missing here.
- Leave Where Your Boards Are open for a few minutes: the ages should change.
- VoiceOver, and the largest text size: the line and the suggestion should be read whole, and nothing should be cut off.
- Ask five people, "If this iPad broke now, what would you lose?"

## Readable copies
- More → Find a Tool, type "obsidian", and open Readable Copies…. Choose a new folder in iCloud Drive: every board that is not locked should be there as a PDF, under its own name. Look in Files on the iPad and on another device.
- Write on a board, close it, and look again within a minute: the PDF should have what you wrote, and no other file a new date.
- Write on a board with a lot of ink and go to the Home Screen without closing it. After a minute look at the PDF on another device: it should have all of the ink. If it is still the old one, open the app again, close the board, and the new one should follow. There must never be a PDF without its ink.
- Do that again and lock the iPad at once.
- Close a very large board, open another at once and write on it: the ink should follow the Pencil as always.
- Rename a board, make a second one with the same name, and delete one: the files should follow, and that of the deleted board should stay until it is gone from Recently Deleted.
- Lock a board: its file should go. Check on the other device, and in Recently Deleted in Files, where iCloud Drive may keep it for 30 days.
- Mark up one of the PDFs in Files, then change its board: your marked-up file should stay, and the new copy should be beside it.
- In Files, choose Remove Download on a copy, then change its board and close it, with and without a network.
- In Airplane Mode, change a board and close it. Then rename the folder in Files, and change another. Then delete the folder: no alert should appear, and the line at the foot of the library should say that the copies are not up to date.
- Choose Markdown Outline with a folder inside an Obsidian vault, and open the files there.
- Restart the iPad, change a board and close it: its copy should follow without the folder having been chosen again.

## Exports and backups
- Export a board with thousands of strokes as PDF, then as PNG, and go on drawing meanwhile: a bar with Cancel should appear after a second, drawing should stay smooth, and the app should not be closed for using too much memory. Try Cancel half-way.
- Print a large board, and check the preview.
- Export Web Page…: the size should be there before Save…. Mail the file to yourself and open it on a phone and on a computer with Windows, both in Airplane Mode: the board should be fitted to the window. Drag, pinch, use the wheel with Control, the arrow keys, and the buttons; search for a word with the browser; go to a frame with the menu.
- The same in Firefox, and in the preview of a mail app, where there may be no buttons.
- Export a web page of a board with a voice note and a video from the iPad's camera, sound and video included: both should play. Where a browser cannot play the video, it should say so and offer to save it.
- Export a web page of a board with a covered answer, keep it covered, and search the file for the answer: it must not be found.
- Give the page to somebody who has never seen one, and ask them to find a frame by its name.
- Library Options → Export All…, into iCloud Drive, into a folder of On My iPad, and onto a USB drive. Pull the drive out half-way: the app should say so.
- Library Options → Back Up Library…, choose a folder and tap Back Up Now. Look at the backup in Files, then turn on Back Up Every Day, restart the iPad, change a board and close it: there should be a second backup, without the folder having been chosen again.
- Back up a library with an encrypted board, restore it, and open the copy with the password. Write on the copy: the original must not change.
- Close a board and go to the Home Screen at once while the daily backup runs. If iPadOS stops it, the folder's name should end in "(Incomplete)", and the next backup should clear it away.
- Library Options → Restore from Backup…, on this iPad and on another that has never seen the folder. Restored boards should be copies in a folder of their own, and shapes you have deleted since should be back in My Shapes.

## Storage
- Library Options → Storage…, with a few hundred boards: the list should be there at once. Compare the total with what Settings → General → iPad Storage says for the app; that also counts the app itself.
- On a board with photos from the camera and a 4K video, choose Make Smaller…. What was freed should be no less than promised, and the photos and the video should look the same at 100%. Try an HDR photo and an HDR video, and look at their brightest parts.
- Annotate a photo with the Pencil first: the marks should lie where they were.
- Start it on a long video, then go to the Home Screen, or lock the iPad. When you come back the board must open, and the page should say what was done and what was not.
- Fill the iPad until about 100 MB are left, and try it: it should say that there is not enough space, and the board should be as it was.
- With two devices syncing: make a board smaller on one while you move one of its photos on the other, offline. The photo should be where you moved it, and still sharp.

## Two devices
- Share Live on one, Join a Nearby Board on the other. Edit the same board from both, then undo on one.
- Send one app to the background and come back.

### Joining by address
- On one device Share This Board, then open Cannot See This Board? under the code. Compare the first address with the one in Settings → Wi-Fi → ⓘ. Read it out to somebody who types it on the other device under Join a Nearby Board → Enter an Address, with the code: the board should open, and edits should go both ways. Is it easy to type, with the colon, on the iPad's keyboard?
- Copy the address and paste it on the other device, with Universal Clipboard or in a message. Do the same with the IPv6 address in square brackets, and with the name of a Mac, such as `my-mac.local:` and the port.
- On the iPad that joins, take away Local Network under Settings → Privacy & Security, and join: after 20 seconds it should say that the app is not allowed to use the local network.
- Turn Wi-Fi off and on again on the device that shares, then lock it for a minute and unlock it: the port should be the same as before. Join again from the other device, which should still have the address in the field.
- Join with a wrong code; after Stop Sharing; with an address of nobody; and with the address of a printer or router and the port 80. Each should say something different, and the last but one within 20 seconds.
- On a guest or school network where the board does not show up under Nearby boards: does the address work? If not, turn on a private network such as Tailscale on both, or join the personal hotspot of one: its address should be in the list, and should work.
- Through a private network with one device on cellular data: the address marked Private network (VPN) should work, and the cellular address should not be in the list.
- With a different version of the app on each device, once there is one that shares differently: it should say so.
- VoiceOver: an address should be read number by number with its dots and colon, and Copy should say which address. What is wrong with a typed address should be read out.

## System
- Lock a board, then reopen it with Face ID, with the device passcode after Face ID fails, and by cancelling. Only cancelling should leave it shut, without asking for the password.
- Remove the app, install it again and import a copy sent earlier: only the password should open it.
- With a locked board open, go to the app switcher: it should show a lock, not the board. Try it again with Version History, a previewed file and a full-screen video open over the board, and with two windows.
- Find "Any Colour You Like" actions in the Shortcuts app. Open `anycolour://note?text=hello` from Safari.
- Assistant → Brainstorm (needs Apple Intelligence switched on).
- VoiceOver: swipe through the items on a board.

## Speed
- A board with several thousand strokes and items: scroll, pinch, draw, and drag a note across writing. `make bench` measures these steps on a Mac; nothing has been measured on an iPad.
- Pinch in: the picture may be coarse while the fingers move and must turn sharp when they rest. Pinch out: no blank edges.
- Colours outside sRGB, and shadows under sticky notes, look the same as in an exported picture.

## A second screen

- Join the iPad to a TV or monitor, by cable and by AirPlay. The other screen should show the board alone, without tools or selection, and follow as you scroll and zoom.
- Turn Audience View off under More: the other screen should mirror the iPad. Turn it on again.
- Present scenes and use the laser pointer: both should show on the other screen. Close the board: it should mirror again.
- With a second screen joined, a bar above the board should offer Follow Me, Hold and Whole Page, also while presenting and in Reading View. It should go when the screen is unplugged. Look at it with the largest text size and in the narrowest window, with the list of boards showing too.
- Tap Hold, then scroll, write, open a cover, close the board and open another: the other screen should not change, not even for a moment. Tap Follow Me: it should show what you see now.
- While holding, pull the cable out and put it back, and drop AirPlay and join again, on a screen of another size too: the same picture should come back, never the iPad's own screen.
- Hold a locked board and go to the Home Screen: the other screen should turn black, and the bar should say Blank when you come back.
- Whole Page on a board with two pages: the screen should show one page with black around it, however you scroll. Go to the other page and tap Show in the bar.
- Hold with a video playing and with the laser pointer down: the other screen should show a still picture.
- Draw on a full board for some minutes while holding, on a large 4K screen: drawing should be as smooth as with no screen joined.
