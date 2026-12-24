/// What people call things, where the menus say something else. Find a Tool looks here too.
enum EverydayWords {
    static func words(for command: String) -> String { all[command] ?? "" }

    /// Every key is the name of a command, which a test makes sure of.
    static let all = tools.merging(inserting) { a, _ in a }.merging(changing) { a, _ in a }
        .merging(sharing) { a, _ in a }.merging(stickers) { a, _ in a }

    private static let tools = [
        "Select": "pointer move pick arrow cursor",
        "Show All Tools": "more missing simple advanced",
        "Start Here Board": "help tutorial learn how beginner guide lesson",
        "Reading View": "read only look view mode hide tools full screen safe",
        "Lasso": "circle around several select",
        "Pan": "hand scroll move around",
        "Draw": "pen pencil write ink sketch handwriting",
        "Erase": "rubber eraser remove wipe",
        "Rectangle": "square box",
        "Ellipse": "circle round oval",
        "Sticky Note": "postit post-it memo card",
        "Text": "type words write label box",
        "Line": "straight connect",
        "Arrow": "connector connect",
        "Frame": "container area region artboard page",
        "Laser Pointer": "point present",
        "Add to Favorites": "keep save pen",
        "Zoom In": "bigger closer magnify larger enlarge",
        "Zoom Out": "smaller further",
        "Actual Size": "100 percent normal",
        "Zoom to Fit": "see everything all whole lost center",
        "Zoom to Selection": "closer",
        "Show Format Inspector": "color settings style panel properties",
        "Paper and Board Settings…":
            "background grid lines dots ruled canvas color dark light mode appearance snap finger pencil "
            + "units scale ruler measure centimeters inches",
    ]

    private static let inserting = [
        "Photo…": "picture image camera roll library",
        "Take Photo": "camera picture image",
        "Scan Documents": "camera paper page",
        "Image or PDF File…": "picture photo document",
        "Create Image…": "ai generate draw picture imagine",
        "Video File…": "movie film clip",
        "Record Audio": "voice sound microphone memo",
        "Attach File…": "document paperclip",
        "Import Canvas or Excalidraw…": "open obsidian",
        "Table": "grid rows columns spreadsheet",
        "Link…": "web website address url",
        "Template…": "layout ready start",
        "Shape Library…": "icons symbols",
    ]

    private static let changing = [
        "Undo": "back mistake oops",
        "Redo": "again forward",
        "Delete": "remove trash bin",
        "Select All": "everything",
        "Copy as Image": "picture screenshot",
        "Duplicate": "clone copy again",
        "Neaten Handwriting…": "tidy clean straighten beautify",
        "Find on Board…": "search look for",
        "Bold": "thick strong",
        "Strikethrough": "cross out",
        "List: Checklist": "to-do todo tick checkbox",
        "List: Bullets": "points",
        "Highlight: Yellow": "marker",
        "Size: Bigger": "larger font",
        "Size: Smaller": "font",
        "Bring to Front": "top above over layer order",
        "Bring Forward": "up above layer order",
        "Send Backward": "down below layer order",
        "Send to Back": "bottom behind under layer order",
        "Align: Left": "line up",
        "Align: Center": "line up",
        "Align: Top": "line up",
        "Distribute Horizontally": "space evenly gaps",
        "Distribute Vertically": "space evenly gaps",
        "Tidy Up": "clean organize arrange grid neat straighten line up",
        "Stack into Columns by Color": "sort organize",
        "Frame Selection": "container surround",
        "Match Size": "same equal",
        "Group": "join together combine",
        "Ungroup": "separate split apart",
        "Lock": "freeze fix stop pin",
        "Unlock": "unfreeze",
        "Flip Horizontal": "mirror reverse",
        "Flip Vertical": "mirror upside down",
        "Rotate Left": "turn spin",
        "Rotate Right": "turn spin",
        "Reset Rotation": "straighten turn",
    ]

    private static let sharing = [
        "Export PDF…": "save file document share",
        "Export PNG…": "save picture image photo share",
        "Export Annotated PDF…": "save marked up notes",
        "Show Web Page on Board": "website browser internet embed live",
        "Export SVG…": "save vector",
        "Export JSON Canvas…": "save obsidian",
        "Send a Copy…": "share give email airdrop someone",
        "Print…": "paper printer airprint",
        "Scenes…": "slides pages views",
        "Audience View": "projector second screen external display tv airplay clean presenter monitor",
        "Present Scenes": "slideshow show start slides presentation",
        "Timer: 5 min": "countdown clock minutes alarm",
        "Timer: Stop Timer": "countdown clock",
        "Version History…": "earlier restore backup old lost",
        "Lock Board…": "password encrypt private secret hide protect face id",
        "Play or Pause": "video sound recording listen watch",
        "Mute or Unmute": "sound quiet silent volume",
        "Open Full Player": "video big screen",
        "Brainstorm…": "ai ideas think generate",
        "Mind Map…": "ai ideas tree generate",
        "Summarise Board": "ai summary summarize short",
        "Make Task Table": "ai todo to-do checklist actions",
        "Share This Board": "live together collaborate people nearby friend",
        "Join a Nearby Board…": "live together collaborate code connect",
        "Sync Settings…": "icloud dropbox devices folder mac ipad backup",
    ]

    private static let stickers = [
        "👍": "thumbs up like yes", "❤️": "heart love", "⭐️": "star favorite", "✅": "check tick done",
        "❌": "cross no wrong", "❓": "question", "❗️": "important", "💡": "idea bulb", "🔥": "fire hot",
        "🎯": "target goal", "🚀": "rocket launch", "🎉": "party celebrate", "👀": "eyes look",
        "🤔": "thinking hmm", "😀": "smile happy face", "📌": "pin",
    ]
}
