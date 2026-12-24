extension ShapeLibrary {
    /// Words that say nothing about which shape is meant.
    static let fillers: Set = [
        "a", "an", "the", "of", "with", "in", "on", "at", "for", "to", "and", "is", "it", "that", "which", "some", "my",
        "me", "please", "draw", "make", "want", "like", "shape", "shaped", "icon", "picture", "drawing", "symbol",
        "outline", "silhouette", "simple", "basic", "big", "small", "large", "little", "tall", "short", "nice",
    ]

    /// Other spellings and forms of words used in shape names.
    static let sameWords = [
        "pointed": "point", "centered": "centred", "three": "3", "four": "4", "five": "5", "six": "6", "seven": "7",
        "eight": "8", "ten": "10", "twelve": "12", "colour": "color", "grey": "gray", "sided": "side",
    ]

    /// Other things people call the shapes, and the names they are filed under.
    static let synonymNames = Array(pictureSynonyms) + Array(diagramSynonyms)

    private static let diagramSynonyms: [String: [String]] = [
        "rectangle": ["Square", "Process", "Rounded Square"], "box": ["Square", "Cube"],
        "oval": ["Circle", "Terminator"],
        "ellipse": ["Circle"], "round": ["Circle"], "disc": ["Circle"], "disk": ["Circle", "Database"],
        "dot": ["Circle"], "pill": ["Capsule"], "stadium": ["Capsule"], "half circle": ["Semicircle"],
        "dome": ["Semicircle"], "wedge": ["Pie"], "slice": ["Pie"], "donut": ["Ring"], "doughnut": ["Ring"],
        "hoop": ["Ring"], "rhombus": ["Diamond"], "lozenge": ["Diamond"], "if": ["Decision"], "choice": ["Decision"],
        "3 side": ["Triangle"], "5 side": ["Pentagon"], "6 side": ["Hexagon"], "8 side": ["Octagon"],
        "honeycomb": ["Hexagon"], "stop sign": ["Octagon", "No Entry"], "die": ["Die"], "dice": ["Die"],
        "cylinder": ["Database"], "server": ["Database"], "start": ["Terminator", "Play"], "end": ["Terminator"],
        "step": ["Process"], "file": ["Document", "Document Page"], "paper": ["Document Page"],
        "page": ["Document Page"], "comment": ["Speech Bubble"], "talk": ["Speech Bubble"],
        "message": ["Speech Bubble", "Envelope"], "dialogue": ["Speech Bubble"], "dialog": ["Speech Bubble"],
        "conversation": ["Chat Bubbles"], "idea": ["Light Bulb", "Thought Bubble"], "thinking": ["Thought Bubble"],
        "dream": ["Thought Bubble"], "loop": ["Circular Arrow", "Cycle Arrows"], "refresh": ["Circular Arrow"],
        "reload": ["Circular Arrow"], "repeat": ["Circular Arrow", "Cycle Arrows"], "undo": ["Return Arrow"],
        "back": ["Arrow Left", "Return Arrow"], "forward": ["Arrow Right", "Fast Forward"],
        "next": ["Arrow Right", "Next Track"], "add": ["Plus"], "subtract": ["Minus"], "sum": ["Sigma"],
        "sigma": ["Sigma"], "tick": ["Check Mark"], "done": ["Check Mark", "Check Circle"], "yes": ["Check Mark"],
        "correct": ["Check Mark"], "x": ["Cross Mark"], "no": ["Cross Mark", "Prohibited"], "wrong": ["Cross Mark"],
        "delete": ["Trash Can", "Cross Mark"], "danger": ["Warning"], "alert": ["Warning", "Bell"],
        "caution": ["Warning"], "forbidden": ["Prohibited", "No Entry"], "help": ["Question Mark"],
        "info": ["Information"],
    ]

    private static let pictureSynonyms: [String: [String]] = [
        "love": ["Heart"], "favourite": ["Heart"], "favorite": ["Heart"], "moon": ["Crescent Moon"],
        "rain": ["Rain Cloud", "Raindrop"], "drop": ["Raindrop", "Teardrop"], "droplet": ["Raindrop"],
        "water": ["Raindrop", "Waves"], "sea": ["Waves"], "ocean": ["Waves"], "snow": ["Snowflake", "Snow Cloud"],
        "storm": ["Storm Cloud"], "thunder": ["Lightning Bolt", "Storm Cloud"], "lightning": ["Lightning Bolt"],
        "electricity": ["Lightning Bolt"], "bolt": ["Lightning Bolt"], "fire": ["Flame"], "hill": ["Mountain"],
        "evergreen": ["Pine Tree"], "christmas tree": ["Pine Tree"], "conifer": ["Pine Tree"], "fir": ["Pine Tree"],
        "clover": ["Four Leaf Clover"], "shamrock": ["Four Leaf Clover"], "toadstool": ["Mushroom"],
        "home": ["House"], "building": ["Office Building", "Skyscraper"], "tower": ["Skyscraper"],
        "skyline": ["City Skyline"], "city": ["City Skyline"], "store": ["Shop"], "chapel": ["Church"],
        "fort": ["Castle"], "location": ["Map Pin"], "place": ["Map Pin"], "map": ["Folded Map", "Map Pin"],
        "mail": ["Envelope"], "email": ["Envelope"], "letter": ["Envelope"], "cup": ["Mug"], "coffee": ["Mug"],
        "tea": ["Mug"], "bulb": ["Light Bulb"], "lightbulb": ["Light Bulb"], "lamp": ["Table Lamp", "Light Bulb"],
        "bin": ["Trash Can"], "garbage": ["Trash Can"], "rubbish": ["Trash Can"], "trash": ["Trash Can"],
        "present": ["Gift"], "cart": ["Shopping Cart"], "basket": ["Shopping Cart"], "bag": ["Shopping Bag"],
        "jigsaw": ["Puzzle Piece"], "spectacles": ["Glasses"], "king": ["Crown"], "queen": ["Crown"],
        "pen": ["Pencil"], "pin": ["Push Pin", "Map Pin"], "label": ["Tag"], "lock": ["Padlock"],
        "unlock": ["Open Padlock"], "search": ["Magnifying Glass"], "magnifier": ["Magnifying Glass"],
        "settings": ["Gear", "Cog"], "cogwheel": ["Cog"], "spanner": ["Wrench"], "beaker": ["Flask"],
        "science": ["Flask"], "timer": ["Stopwatch", "Hourglass"], "time": ["Clock"], "watch": ["Stopwatch", "Clock"],
        "weight": ["Dumbbell"], "winner": ["Trophy", "Medal"], "prize": ["Trophy", "Award Ribbon"],
        "award": ["Trophy", "Award Ribbon", "Medal"], "photo": ["Camera"], "video": ["Video Camera"],
        "telephone": ["Phone"], "mobile": ["Phone"], "smartphone": ["Phone"], "ipad": ["Tablet"],
        "computer": ["Laptop", "Monitor"], "screen": ["Monitor", "Display"], "mic": ["Microphone"],
        "music": ["Music Note", "Beamed Notes"], "song": ["Music Note"], "sound": ["Speaker"], "volume": ["Speaker"],
        "mute": ["Muted Speaker"], "automobile": ["Car"], "lorry": ["Truck"], "bike": ["Bicycle"],
        "cycle": ["Bicycle"], "plane": ["Airplane", "Paper Plane"], "aeroplane": ["Airplane"], "jet": ["Airplane"],
        "boat": ["Sailboat", "Ship"], "yacht": ["Sailboat"], "spaceship": ["Rocket", "Flying Saucer"],
        "ufo": ["Flying Saucer"], "balloon": ["Balloon", "Hot Air Balloon"], "paw": ["Paw Print"],
        "kitten": ["Cat"], "puppy": ["Dog"], "hound": ["Dog"], "bunny": ["Rabbit"], "hare": ["Rabbit"],
        "tortoise": ["Turtle"], "world": ["Globe"], "earth": ["Globe"], "planet": ["Globe"],
        "happy": ["Smiley"], "smile": ["Smiley"], "face": ["Smiley", "Neutral Face"], "sad": ["Sad Face"],
        "user": ["Person"], "human": ["Person"], "team": ["People"], "crowd": ["People"], "boy": ["Man"],
        "girl": ["Woman"], "ok": ["Thumbs Up", "Check Mark"], "vision": ["Eye"], "goal": ["Target", "Flag"],
        "bullseye": ["Target"], "wifi": ["Wi-Fi"], "wireless": ["Wi-Fi"], "recycling": ["Recycle"],
        "medical": ["Hospital"], "camping": ["Tent"], "sparkle": ["Sparkle", "Sparkles"], "boom": ["Explosion"],
        "bang": ["Explosion"], "scroll": ["Vertical Scroll", "Horizontal Scroll"], "ribbon": ["Ribbon Banner"],
    ]
}
