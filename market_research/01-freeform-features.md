# 01 - Apple Freeform: feature inventory (iPad)

Rows F001-F162 in [`data/features.csv`](data/features.csv) are the Freeform inventory covered here; rows F200-F216 and F300-F303 are comparison and quality dimensions added for [03](03-feature-matrix.md) and [05](05-recommended-features.md). Sources resolve through [`data/sources.csv`](data/sources.csv). Method: every page of the iPad User Guide's Freeform chapter (21 pages, [S001]-[S021]) was opened on 2026-12-23, then cross-checked against the Mac guide contents [S022], the iPadOS 26 release notes [S023], the Creator Studio support pages [S024] [S029] and four Apple newsroom posts [S025]-[S028].

:::note Reading the "since" column
Apple's pages rarely give an introduction version. `unknown` means the pages read do not say, not that the feature is old. Version strings are copied from the page that states them, including its own inconsistencies (the iPad guide says "iOS 27.3" on an iPad page).
:::

## Commercial model

| Item | Fact | Source |
|---|---|---|
| Base app | Free, bundled with every new iPhone, Mac and iPad; stays free for all users | [S025] [S024] |
| Paid layer | Apple Creator Studio: $12.99/month or $129/year at the 2026-01 launch; students and educators $2.99/month or $29.99/year. Regional price is on Apple's page | [S025] [S024] |
| What the subscription unlocks in Freeform | Image generation, Super Resolution, Auto Crop, Pixelmator Pro round-trip, shape generation, watermark removal on premium Content Hub images | [S009] [S005] [S008] [S019] |
| Usage caps | AI features have a monthly limit; extra packs are bought through another Creator Studio app | [S009] [S005] |
| If you cancel | Freeform and your boards stay; the intelligence features go | [S024] |
| Platforms | Mac, iPad, iPhone, Apple Vision Pro. No other platform is listed | [S024] |

## Feature inventory by area

Counts: 81 rows; 73 free, 6 paid (F045, F080-F083, F085), 1 mixed (F077), 1 with no stated tier (F084).

| Area | What is documented | IDs |
|---|---|---|
| Canvas | No page size; the canvas grows with content. Pinch zoom with a percentage menu. Autosave. Dot grid, preset and custom colours, adaptive Dark Mode (the last two from iOS 27.3 per the guide) | F001-F006 |
| Ink | Pencil or finger. Pens, fill, ruler, hold-to-straighten, lasso on strokes, Scribble. Handwriting is recognised, so it is searchable, copyable as text, translatable, refinable and spell-corrected in the user's own hand. Handwritten maths is solved inline. Scratch-out erases | F010-F021 |
| Text | Text boxes, sticky notes with lists, text inside shapes, font and alignment controls | F030-F033 |
| Shapes | Hundreds of shapes, handle-based editing, boolean combine and break apart, lines and arrows, strokes smoothed into shapes, text-to-shape (paid) | F040-F045 |
| Diagrams | Drag-out connectors with a shape picker, three line styles, re-attachable endpoints, quick-add of evenly spaced shapes | F050-F052 |
| Tables | Added in iPadOS 26.2. Cells hold text, images, documents and drawings; items can be attached to cells and cells autogrow | F060-F062 |
| Media | Photos, video, stickers, files, links, document scan to PDF, crop and mask, background removal, mask with shape, share-sheet capture from other apps, premium Content Hub images | F070-F077 |
| AI (paid) | Image generation, Super Resolution, Auto Crop, Pixelmator Pro edit, Writing Tools on handwriting | F080-F085 |
| Styling | Copy and paste style, save as insert style, text styles | F090 F091 |
| Layout | Move, rotate, resize, Match Size, three multi-select methods, align, distribute, group, front and back, lock, snap to grid and three kinds of guides | F100-F106 |
| Collaboration | Real-time editing, participant cursors, Follow Along, link sharing, per-person permissions, co-ownership, access requests, shared folders, per-user undo | F110-F116 |
| Presentation | Scenes: saved views that can be renamed, reordered, reframed, exported or printed | F120 F121 |
| Organisation | Folders and subfolders, favourites, sort, groups, 30-day Recently Deleted, search across all boards including handwriting and filenames | F130-F133 |
| Sharing and export | Send-a-copy link (30 days), PDF, print, Shortcuts, hardware keyboard shortcuts | F140-F145 |
| Accessibility and privacy | VoiceOver descriptions, analytics opt-out | F150 F151 |
| Platform | Apple only; iCloud sync; visionOS can pull multiple items into space | F160-F162 |

## Structural limits visible in Apple's own documentation

These are product constraints stated or directly implied by the pages. They are candidate gaps for a competitor; whether users complain about them is tested in [04-user-demand.md](04-user-demand.md).

| Limit | Evidence |
|---|---|
| Collaboration needs an Apple Account, iCloud with Freeform enabled, two-factor authentication and everyone online | [S012] |
| Shared boards live only in the owner's iCloud; sending a copy uses a link that expires in 30 days | [S012] [S013] |
| Only a top-level folder can be shared | [S012] |
| Layering is two-state: Back or Front | [S011] |
| Apple Pencil draws by default and does not select or scroll unless a setting is changed | [S003] [S011] |
| Export documented as PDF and print; a PNG is by screenshot or paste only | [S013] |
| Scenes are framed per device, so a scene captured on a Mac can look different on an iPad in portrait | [S015] |
| Backups other than iCloud mean an encrypted device backup | [S021] |
| Boards are encrypted in transit and on server with Apple holding the keys; end-to-end only if the user opts into Advanced Data Protection, and Send a Copy links are stored unencrypted while active | [S662] |
| No other platform than Mac, iPad, iPhone and Vision Pro; shared links open on those devices only | [S024] [S652] |
| No board size, object count or file size limit is stated in the pages read. This is absence from those pages, not proof of no limit | [S001]-[S021] |

## Mac guide topics and where they land

The Mac guide [S022] is the only complete contents list found. Each topic maps to a feature row or is stated as an exclusion.

| Mac guide topic | Rows or status |
|---|---|
| Welcome, Get started | F001 |
| Create a board | F001-F003 F076 |
| Add a sticky note, Add text | F030-F033 |
| Add a shape, line, or arrow | F040-F045 |
| Add a table | F060-F062 |
| Add a diagram | F050-F052 |
| Add images and scans | F070-F075 |
| Generate and edit images | F080-F083 |
| Draw and sketch | F010-F021. The Creator Studio post says drawing on Mac arrives with macOS 27 [S026]; the iPad guide documents it fully |
| Add a link, Add other files | F070 F071 |
| Add a description to an item | F150 |
| Add items from another app | F076 |
| Copy and paste | F070 F090 |
| Move, Resize, Align, Rotate, Arrange, Lock | F100-F106 |
| Navigate and present scenes | F120 F121 |
| Search your boards | F133 |
| Share a board, Collaborate on a shared board | F110-F116 |
| Organize in folders | F130 |
| Delete or recover | F132 |
| Export as PDF, Send a copy | F140 F141 |
| Change a board's appearance | F004-F006 |
| Subscribe to Apple Creator Studio | F077 F080-F083; price in the table above |
| Privacy and analytics | F151 |
| Keyboard shortcuts and gestures | F145 |
| Copyright and trademarks | Excluded: legal notice |
| iPad-only pages: Print, Apply consistent styles | F142 F090 |

## Known uncertainty

- The guide's version selector read "iPadOS 27" while the iPadOS 26 release notes [S023] list only 26.2 and 26.4 Freeform items. Features sourced only from the iPad guide or newsroom carry the version that page states.
- Creator Studio prices are the launch figures in [S025]; Apple's regional page was not opened.
- Writing Tools on handwriting [S027] does not say whether it needs a subscription, so its tier is `unknown`.
