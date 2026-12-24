extension WebPage {
    /// Works in a page without it too: then the whole board shows, and there are no buttons.
    static let style = """
        :root { color-scheme: light dark; font: 1rem -apple-system, system-ui, sans-serif }
        body { margin: 0; height: 100vh; height: 100dvh; display: flex; flex-direction: column;
            background: Canvas; color: CanvasText }
        header { display: flex; flex-wrap: wrap; align-items: center; gap: 0 12px; padding: 4px 12px }
        h1 { flex: 1; min-width: 6em; margin: 8px 0; font-size: 1.1rem; overflow: hidden; white-space: nowrap;
            text-overflow: ellipsis }
        button, select, #save { font: inherit; min-width: 44px; min-height: 44px }
        select { max-width: 12em }
        main { flex: 1; min-height: 0; overflow: auto; overscroll-behavior: none; touch-action: pan-x pan-y;
            cursor: grab }
        #board { display: block; width: 100%; height: 100% }
        /* Letters keep their shape at every zoom, which also spares Safari measuring them again. */
        #board text { cursor: text; text-rendering: geometricPrecision }
        #board a, #board a text, [data-clip], [data-clip] text { cursor: pointer }
        .dragging, .dragging text { cursor: grabbing !important }
        dialog { max-width: 90vw }
        dialog video { max-width: 100%; max-height: 70vh }
        #save { display: inline-block; line-height: 44px; margin-right: 24px }
        @media print {
            header { display: none }
            main { overflow: visible }
            #board { width: 100% !important; height: 100% !important }
        }

        """

    /// Moving about is the browser's own scrolling, which is smooth, knows every device, and lets its search show
    /// what it has found. Zooming changes the size of the drawing.
    static let script = #"""
        "use strict";
        {
            const get = (id) => document.getElementById(id);
            const view = document.querySelector("main");
            const board = get("board");
            const [left, top, width, height] = board.getAttribute("viewBox").split(" ").map(Number);

            // Window points for each point of the board that show all of this much of it.
            const fitting = (w, h) => Math.min(view.clientWidth / w, view.clientHeight / h);
            // Browsers cannot lay out anything longer than some 17 million points.
            const most = Math.max(fitting(width, height), Math.min(8, 1.5e7 / Math.max(width, height)));
            let zoom = 1;
            let isFitted = true;
            // The place on the board that is in the corner of the drawing, which fills the window at least.
            let [originX, originY] = [left, top];

            // Shows the place (x, y) of the board at (atX, atY) in the window, or as near to it as there is board.
            function show(wanted, x, y, atX = view.clientWidth / 2, atY = view.clientHeight / 2) {
                const least = fitting(width, height);
                zoom = Math.max(least, Math.min(most, wanted));
                isFitted = zoom === least;
                const across = Math.max(view.clientWidth, width * zoom);
                const down = Math.max(view.clientHeight, height * zoom);
                originX = left + (width - across / zoom) / 2;
                originY = top + (height - down / zoom) / 2;
                board.style.width = across + "px";
                board.style.height = down + "px";
                board.setAttribute("viewBox", [originX, originY, across / zoom, down / zoom].join(" "));
                view.scrollLeft = (x - originX) * zoom - atX;
                view.scrollTop = (y - originY) * zoom - atY;
                rule();
            }

            function fit() {
                // Scroll bars that take up room are about to go, so they must not count.
                view.style.overflow = "hidden";
                show(0, left, top);
                view.style.overflow = "";
            }

            function zoomBy(factor, atX = view.clientWidth / 2, atY = view.clientHeight / 2) {
                const x = originX + (view.scrollLeft + atX) / zoom;
                const y = originY + (view.scrollTop + atY) / zoom;
                show(zoom * factor, x, y, atX, atY);
            }

            // The lines of the paper stay as thin, and get fewer before they merge.
            function rule() {
                for (const paper of document.querySelectorAll("pattern")) {
                    let times = 1;
                    while (paper.dataset.spacing * zoom * times < 12) times *= 2;
                    const place = paper.getAttribute("patternTransform");
                    paper.setAttribute("patternTransform", place.replace(/scale\(.*?\)/, `scale(${times})`));
                    const lines = paper.firstElementChild;
                    lines.setAttribute("stroke-width", lines.dataset.width / Math.min(1, zoom) / times);
                }
            }

            // Buttons and keys

            get("in").onclick = () => zoomBy(1.4);
            get("out").onclick = () => zoomBy(1 / 1.4);
            get("fit").onclick = fit;
            if (get("places")) {
                get("places").onchange = (event) => {
                    const [x, y, w, h] = event.target.value.split(" ").map(Number);
                    show(fitting(w, h) * 0.95, x + w / 2, y + h / 2);
                    // So that the same place can be chosen again.
                    event.target.selectedIndex = 0;
                };
            }
            const keys = {
                ArrowLeft: () => view.scrollBy(-60, 0), ArrowRight: () => view.scrollBy(60, 0),
                ArrowUp: () => view.scrollBy(0, -60), ArrowDown: () => view.scrollBy(0, 60),
                "+": get("in").onclick, "=": get("in").onclick, "-": get("out").onclick, "0": fit,
            };
            addEventListener("keydown", (event) => {
                const isTaken = event.ctrlKey || event.metaKey || event.altKey;
                if (isTaken || event.target.matches("select, dialog *") || !Object.hasOwn(keys, event.key)) return;
                event.preventDefault();
                keys[event.key]();
            });

            // Mouse and trackpad. Whoever presses on words selects them.

            view.addEventListener("mousedown", (event) => {
                if (event.button !== 0 || event.target.closest("text, a, [data-clip]")) return;
                // The bars at the edges.
                if (event.offsetX > view.clientWidth && event.target === view) return;
                event.preventDefault();
                getSelection().removeAllRanges();
                view.classList.add("dragging");
                const move = (next) => view.scrollBy(-next.movementX, -next.movementY);
                addEventListener("mousemove", move);
                addEventListener("mouseup", () => {
                    removeEventListener("mousemove", move);
                    view.classList.remove("dragging");
                }, { once: true });
            });

            // Zooms about a place in the window.
            const zoomAt = (factor, x, y) => {
                const box = view.getBoundingClientRect();
                zoomBy(factor, x - box.left, y - box.top);
            };
            view.addEventListener("wheel", (event) => {
                // A pinch on a trackpad comes as this too.
                if (!event.ctrlKey && !event.metaKey) return;
                event.preventDefault();
                const step = event.deltaY * (event.deltaMode ? 16 : 1);
                zoomAt(Math.exp(-Math.max(-25, Math.min(25, step)) / 100), event.clientX, event.clientY);
            }, { passive: false });

            // Safari says it in its own words, and on a Mac only so.
            let last = 1;
            for (const name of ["gesturestart", "gesturechange"]) {
                addEventListener(name, (event) => {
                    event.preventDefault();
                    if (name === "gesturechange" && !("ontouchstart" in window)) {
                        zoomAt(event.scale / last, event.clientX, event.clientY);
                    }
                    last = event.scale;
                }, { passive: false });
            }

            // Two fingers

            let apart = 0;
            const pinch = (event) => {
                if (event.touches.length !== 2) return;
                event.preventDefault();
                const [a, b] = event.touches;
                const now = Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
                if (event.type === "touchmove" && apart > 0) {
                    zoomAt(now / apart, (a.clientX + b.clientX) / 2, (a.clientY + b.clientY) / 2);
                }
                apart = now;
            };
            view.addEventListener("touchstart", pinch, { passive: false });
            view.addEventListener("touchmove", pinch, { passive: false });

            // Sound and video

            const player = get("player");
            function play(card) {
                const source = get("media" + card.dataset.clip);
                const text = source.textContent;
                const parts = [];
                for (let i = 0; i < text.length; i += 1 << 20) {
                    parts.push(Uint8Array.from(atob(text.slice(i, i + (1 << 20))), (letter) => letter.charCodeAt(0)));
                }
                const type = source.dataset.type;
                const url = URL.createObjectURL(new Blob(parts, { type }));
                const media = document.createElement(type.startsWith("video") ? "video" : "audio");
                media.controls = media.autoplay = media.playsInline = true;
                media.onerror = () => { get("trouble").hidden = false; };
                media.src = url;
                get("trouble").hidden = true;
                get("playing").textContent = card.dataset.name;
                get("screen").replaceChildren(media);
                get("save").href = url;
                get("save").download = card.dataset.name;
                player.onclose = () => {
                    media.pause();
                    get("screen").replaceChildren();
                    URL.revokeObjectURL(url);
                };
                player.showModal();
            }
            get("close").onclick = () => player.close();
            for (const card of document.querySelectorAll("[data-clip]")) {
                card.setAttribute("role", "button");
                card.setAttribute("tabindex", "0");
                card.setAttribute("aria-label", "Play " + card.dataset.name);
                card.onclick = () => play(card);
                card.onkeydown = (event) => {
                    if (event.key === "Enter" || event.key === " ") {
                        event.preventDefault();
                        play(card);
                    }
                };
            }

            get("tools").hidden = false;
            fit();
            new ResizeObserver(() => { if (isFitted) fit(); else zoomBy(1); }).observe(view);
        }
        """#
}
