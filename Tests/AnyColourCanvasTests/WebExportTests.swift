#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing
    import WebKit

    @testable import AnyColourCanvas

    /// A page is opened and used as whoever gets the file does, in the browser that every Mac has.
    @MainActor
    @Suite(.serialized)
    struct WebExportTests {
        private func text(_ x: Double, _ y: Double, _ words: String) -> Item {
            Item(content: .text(TextBox(frame: Rect(x: x, y: y, width: 200, height: 60), text: words)))
        }

        private func frame(_ box: Rect, _ title: String) -> Item {
            var shape = Shape(kind: .rectangle, frame: box, fill: RGBA(r: 0.5, g: 0.5, b: 0.55, a: 0.1), text: title)
            shape.container = true
            return Item(content: .shape(shape))
        }

        /// Pressed harder in the middle.
        private func written(_ x: Double, _ y: Double) -> Stroke {
            var stroke = scrawl(x, y)
            stroke.points = (0..<60).map { i in
                let t = Double(i)
                var point = stroke.points[0]
                (point.x, point.y) = (x + t * 3, y + 30 * sin(t / 6))
                (point.width, point.height) = (3 + 4 * sin(t / 59 * .pi), 3)
                return point
            }
            return stroke
        }

        private func drawing() -> Board {
            var note = Sticky(frame: Rect(x: 200, y: 0, width: 160, height: 120), text: "A note\nthat has two lines")
            note.color = .yellow
            var turned = Item(content: .sticky(note), rotation: 0.3)
            turned.meta.link = "https://example.com"
            return Board(
                title: "Drawing",
                items: [
                    box(0, 0, .blue, "blue"), turned, ink(written(20, 160)), text(300, 160, "Some words"),
                    frame(Rect(x: 0, y: 240, width: 500, height: 160), "Results"), box(40, 280, .red),
                ])
        }

        @Test(arguments: [nil, BoardAppearance.dark])
        func aPageLooksAsTheBoardDoes(_ appearance: BoardAppearance?) async throws {
            var board = drawing()
            board.appearance = appearance
            let shown = try await OpenPage(BoardExport(board.asItLooks), clips: [:], runsScripts: true).picture()
            let drawn = try Raster.fitted(board, like: shown, dark: appearance == .dark)
            #expect(shown.share(unlike: drawn, by: 96) < 0.01, "letters differ a little, and nothing else")
        }

        /// The first is what the others are drawn from, but not how it is shown.
        @Test func everyCopyOfAPictureShows() async throws {
            let photo = try Exporter.png(Board(title: "p", items: [box(0, 0, .blue, "a"), box(200, 60, .red, "b")]))
            var first = Picture(frame: Rect(x: 0, y: 0, width: 200, height: 160), asset: "photo")
            (first.mask, first.flipHorizontal) = (.ellipse, true)
            var part = Picture(frame: Rect(x: 240, y: 0, width: 200, height: 160), asset: "photo")
            part.crop = Rect(x: 0.5, y: 0.25, width: 0.5, height: 0.75)
            let whole = Picture(frame: Rect(x: 0, y: 200, width: 440, height: 200), asset: "photo")
            var items = [first, part, whole].map { Item(content: .picture($0)) }
            (items[0].meta.opacity, items[1].rotation) = (0.2, 0.4)
            let board = Board(title: "Copies", items: items)
            let images = Artwork(["photo": try #require(Exporter.decode(photo))])
            let page = try await OpenPage(BoardExport(board, images: images), files: ["photo": photo])
            let shown = try await page.picture()
            let drawn = try Raster.fitted(board, images, like: shown, dark: false)
            #expect(shown.share(unlike: drawn, by: 96) < 0.01)
        }

        @Test(arguments: Paper.allCases)
        func thePaperIsWhereItIsOnTheBoard(_ paper: Paper) async throws {
            // At twice its size, so that the lines are along pixels.
            let nothing = TextBox(frame: Rect(x: 0, y: 0, width: 402, height: 152), text: "")
            var board = Board(title: "Paper", items: [Item(content: .text(nothing))])
            board.paper = paper
            let page = try await OpenPage(board)
            let shown = try await page.picture()
            let drawn = try Raster.fitted(board, like: shown, dark: false)
            #expect(try await page.zoom() == 2)
            #expect(shown.share(unlike: drawn, by: 16) < 0.004)
            board.showsGrid = false
            let blank = try Raster.fitted(board, like: shown, dark: false)
            #expect(drawn.share(unlike: blank, by: 16) > 0.004, "there was something to see")
        }

        @Test(arguments: ["", " \n", "\u{1}"])
        func aPageOfABoardWithoutANameHasOne(title: String) async throws {
            var board = drawing()
            board.title = title
            #expect(try await OpenPage(board).ask("return document.title") == "\"Board\"")
        }

        @Test func withoutScriptsTheWholeBoardStillShows() async throws {
            let page = try await OpenPage(BoardExport(drawing()), clips: [:], runsScripts: false)
            #expect(try await page.numbers("return [get('tools').getClientRects().length]") == [0])
            let shown = try await page.picture()
            #expect(shown.share(unlike: try .fitted(drawing(), like: shown, dark: false), by: 96) < 0.01)
        }

        @Test func buttonsKeysAndTheMenuMoveAboutTheBoard() async throws {
            let board = drawing()
            let page = try await OpenPage(board)
            // Scroll bars that take up room, as on Windows, and on a Mac with a mouse.
            _ = try await page.ask(
                """
                const style = document.createElement("style");
                style.textContent = "main::-webkit-scrollbar { width: 15px; height: 15px }";
                document.head.append(style);
                """)
            let fitted = try await page.zoom()
            _ = try await page.ask("get('in').click(); get('in').click()")
            #expect(abs(try await page.zoom() / fitted - 1.96) < 0.01)
            // In one go, as the page may still be settling after the zoom.
            let press = """
                const m = document.querySelector("main");
                const before = m.scrollLeft;
                document.body.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }));
                return [m.scrollLeft - before];
                """
            #expect(try await page.numbers(press) == [60])

            let names = try await page.ask(
                "return [...document.querySelectorAll('#places optgroup')].map(g => g.label)")
            #expect(names == #"["Frames"]"#)
            let choose = """
                const menu = get("places");
                menu.selectedIndex = 1;
                menu.dispatchEvent(new Event("change"));
                const words = [...document.querySelectorAll("tspan")].find((e) => e.textContent === "Results");
                const [title, view] = [words, document.querySelector("main")].map((e) => e.getBoundingClientRect());
                return [title.top - view.top, title.left - view.left];
                """
            let title = try await page.numbers(choose)
            #expect(title[0] > 0 && (0..<40).contains(title[1]), "the frame fills the window, with its title")
            _ = try await page.ask("get('fit').click()")
            #expect(try await page.zoom() == fitted)
        }

        @Test func theBrowsersOwnSearchGoesToTheWords() async throws {
            var board = drawing()
            board.items.append(text(6_000, 4_000, "Far away"))
            let page = try await OpenPage(board)
            _ = try await page.ask("for (let i = 0; i < 9; i++) get('in').click()")
            let window = NSWindow(
                contentRect: page.view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            // The animation of closing holds a thread until the display has shown it.
            window.animationBehavior = .none
            window.contentView = page.view
            defer { window.close() }
            #expect(try await page.view.find("far away", configuration: WKFindConfiguration()).matchFound)
            let place = """
                const words = [...document.querySelectorAll("tspan")].find((e) => e.textContent === "Far away");
                const box = words.getBoundingClientRect();
                return [box.left, box.top, box.right, box.bottom];
                """
            let box = try await page.numbers(place)
            #expect(box[0] > 0 && box[1] > 0 && box[2] < OpenPage.size.width && box[3] < OpenPage.size.height)
        }

        @Test func nothingWrittenOnABoardRunsAndNothingIsFetched() async throws {
            let nasty = "</title></svg><script>window.ran = 1</script><img src=x onerror=\"window.ran = 1\">"
            var board = drawing()
            board.title = nasty
            board.items += [text(0, 500, nasty), frame(Rect(x: 0, y: 700, width: 100, height: 100), nasty)]
            board.scenes = [BoardScene(name: nasty, rect: Rect(x: 0, y: 0, width: 10, height: 10))]
            for (i, url) in ["https://a.example/?a=1&b=\"", "javascript:window.ran=1", "file:///etc/passwd"]
                .enumerated()
            {
                let box = Rect(x: 600, y: Double(i) * 100, width: 200, height: 80)
                board.items.append(Item(content: .link(LinkCard(frame: box, url: url, title: "Link"))))
            }
            let other = BoardCard(frame: Rect(x: 600, y: 400, width: 200, height: 80), board: UUID(), title: "Other")
            var mail = Item(content: .board(other))
            mail.meta.link = "mailto:a@b.example"
            board.items.append(mail)
            let page = try await OpenPage(board)
            #expect(
                try await page.ask("return [window.ran ?? 0, document.scripts.length, document.images.length]")
                    == "[0,1,0]")
            #expect(try await page.ask("return document.title === document.querySelector('h1').textContent") == "true")
            #expect(try await page.ask("return document.title").contains("window.ran"))
            let links = try await page.ask(
                "return [...document.querySelectorAll('a[href]')].map((link) => link.getAttribute('href'))"
            )
            #expect(links == #"["https://example.com","https://a.example/?a=1&b=\"","mailto:a@b.example"]"#)

            let loaded = "performance.getEntriesByType('resource').filter(e => !e.name.startsWith('data:')).length"
            #expect(try await page.ask("return \(loaded)") == "0")
            let refused = """
                let blocked = 0;
                addEventListener("securitypolicyviolation", () => { blocked += 1; });
                const late = document.createElement("script");
                late.textContent = "window.ran = 1";
                document.body.append(late);
                await fetch("https://a.example").catch(() => { blocked += 1; });
                await new Promise((go) => setTimeout(go));
                return [window.ran ?? 0, blocked > 1];
                """
            #expect(try await page.ask(refused) == "[0,true]")
        }

        /// Whether it can be heard is for people to try: WebKit loads no sound for a page that nobody sees.
        @Test func aSoundIsHandedToThePlayerWholeAndOnlyWhenAskedFor() async throws {
            // Longer than the page takes at a time.
            let sound = Data((0..<900_000).map { UInt8(truncatingIfNeeded: $0 * 7 + $0 >> 9) })
            var board = drawing()
            for (i, name) in ["Voice <note>", "Other"].enumerated() {
                let box = Rect(x: 0, y: 500 + Double(i) * 80, width: 260, height: 56)
                board.items.append(Item(content: .file(FileCard(frame: box, asset: name, name: name))))
            }
            // Cut to a shape, by a clip of another sort.
            let mask = Stroke.Mask(
                evenOdd: false, elements: [.move(x: 0, y: 0), .line(x: 90, y: 0), .line(x: 0, y: 90)])
            var cut = written(20, 160)
            cut.mask = mask
            board.items.append(ink(cut))
            let clips = ["Voice <note>": WebClip(type: "audio/mp4", data: sound)]
            let page = try await OpenPage(BoardExport(board), clips: clips, runsScripts: true)
            let names = "return [...document.querySelectorAll('[data-clip]')].map(card => card.ariaLabel)"
            #expect(try await page.ask(names) == #"["Play Voice <note>"]"#)
            let play = """
                const make = URL.createObjectURL;
                URL.createObjectURL = (blob) => { window.made = blob; return make(blob); };
                document.querySelector("[data-clip]").dispatchEvent(new MouseEvent("click", { bubbles: true }));
                const bytes = new Uint8Array(await window.made.arrayBuffer());
                const sum = bytes.reduce((sum, byte, i) => (sum * 31 + byte) % 1000003, 0);
                const isOpen = get("player").open && document.querySelector("#screen audio");
                return [bytes.length, sum, isOpen ? 1 : 0];
                """
            let sum = sound.reduce(0) { ($0 * 31 + Int($1)) % 1_000_003 }
            #expect(try await page.numbers(play) == [Double(sound.count), Double(sum), 1])
        }
    }
#endif
