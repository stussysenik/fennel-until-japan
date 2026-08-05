;; core.fnl — the deck bootstrap: one pump, two hosts
;;
;; The factory wiring lives here: registries into the store, the root
;; vdom (slides, chrome, rail, grain, cursor), the deterministic frame
;; loop, and the seam to the JS host. The browser is an effect: every
;; frame it calls pump(t) and receives nothing back but host ops.
;; Tests never load this module — they drive the same registries
;; directly against the fake DOM.

(local atoms (require :untiljapan.atoms))
(local deck (require :untiljapan.deck))
(local layout (require :untiljapan.layout))
(local host (require :untiljapan.host))
(local json (require :untiljapan.json))
(local vdom (require :untiljapan.vdom))
(local store (require :untiljapan.store))
(local seed (require :untiljapan.seed))
(local events (require :untiljapan.events))
(local subs (require :untiljapan.subs))
(local audio (require :untiljapan.audio))
(local texture (require :untiljapan.texture))
(local cursor (require :untiljapan.cursor))
(local visualizer (require :untiljapan.visualizer))
(local molecules (require :untiljapan.molecules))
(local hero (require :untiljapan.slides.hero))
(local music (require :untiljapan.slides.music))
(local newsletter (require :untiljapan.slides.newsletter))

(local slide-builders {:hero hero.slide-hero
                       :music music.slide-music
                       :newsletter newsletter.slide-newsletter
                       :visualizer visualizer.slide-visualizer})

;; ── frame state — the only non-db state in the deck ──────────────
;; Pointer, chrome rects and the diff cursor are frame machinery, not
;; app state: they move with the clock, they never enter the store.

(local state {:st (store.create-store)
              :prev nil
              :viewport {:w 1440 :h 900 :dpr 2}
              :rects nil
              :pointer {:x 0 :y 0 :hover? false}
              :nodes {}
              :frame 0
              :last-t nil
              :reduced-motion false})

;; ── the keyword seam ─────────────────────────────────────────────
;; The host protocol is JSON, and JSON has no keywords. Event intents
;; that carry deck vocabulary (slide ids, panel keys) cross the bridge
;; as strings and are restored here, in one place, so handlers always
;; see the shape the registries expect.

(local ui-keys {:hero :hero :music :music :newsletter :newsletter :visualizer :visualizer
                :visible? :visible? :animations? :animations? :grid-lines? :grid-lines?
                :hero? :hero? :music? :music? :newsletter? :newsletter? :visualizer? :visualizer?})

(fn restore-key [v]
  (if (and (= (type v) :string) (. ui-keys v))
      (. ui-keys v)
      v))

;; ── the slides ───────────────────────────────────────────────────
;; All four spreads are always in the tree (stable diff); the active
;; one carries the slide-in-view class that triggers the entrances.
;; Slide toggles in the rail take a spread out of the stack entirely.

(fn slide-node [id st]
  (let [panel (store.sub! st :pitch-panel)
        active (store.sub! st :active-slide)
        on? (= id active)]
    (if (. panel (.. id "?"))
        (vdom.h :div {:attrs {:class (atoms.cx "absolute inset-0 z-10 transition-all duration-[1000ms] ease-out"
                                                (if on? "slide-in-view opacity-100 scale-100"
                                                    "opacity-0 scale-[0.985] pointer-events-none"))}}
                [((. slide-builders id) st)])
        nil)))

(fn slide-stack [st]
  (vdom.h :div {:attrs {:class "absolute inset-0 z-10"}}
          (icollect [_ s (ipairs (store.sub! st :slides))]
            (slide-node s.id st))))

;; ── the chrome — solver rects, or the CSS fallback ───────────────
;; When chrome-rects is feasible the solved rects are handed to the
;; host as inline geometry; below the breakpoint the CSS classes take
;; over (documented degradation: constraints yield, never lie).

(fn find-rect [id]
  (when (and state.rects state.rects.ok)
    (accumulate [found nil _ r (ipairs state.rects.rects)]
      (if (= r.id id) r found))))

(fn rect-style [rect]
  (.. "left:" (math.floor rect.x) "px;top:" (math.floor rect.y)
      "px;width:" (math.floor rect.w) "px;height:" (math.floor rect.h) "px"))

(fn apply-chrome [node id]
  (let [rect (find-rect id)]
    (when rect
      (let [props (or node.props {})
            cur (or (and props.attrs props.attrs.style) props.style "")]
        (when (not props.attrs) (tset props :attrs {}))
        (tset props.attrs :style
              (if (= cur "") (rect-style rect) (.. cur ";" (rect-style rect))))))
    node))

;; the console — the bottom slot: the node tags, the grade readout
(fn console-bar [st]
  (let [index (store.sub! st :active-slide-index)
        grade (store.sub! st :color-mode)
        active-tag (. deck.console-tags (+ index 1))]
    (vdom.h :div {:attrs {:class (atoms.cx "absolute bottom-0 inset-x-0 h-12 flex items-center justify-between px-8 md:px-12 font-mono text-[9px] tracking-[0.35em] uppercase select-none mix-blend-difference text-white/70"
                                          atoms.layer.chrome)}}
            [(vdom.h :div {:attrs {:class "flex items-center gap-8"}}
                     (icollect [_ tag (ipairs deck.console-tags)]
                       (vdom.h :span {:attrs {:class (if (= tag active-tag) "text-brand" "opacity-35")}}
                               [tag])))
             (vdom.h :div {:attrs {:class "flex items-center gap-6"}}
                     [(vdom.h :span {:attrs {:class "text-brand"}} [(atoms.roman (+ index 1))])
                      (vdom.h :span {} [(if (= grade :chroma) "CHROMA" "MONO")])])])))

;; the grid — the review lens for R2: the solved column geometry
(fn grid-overlay [st]
  (let [panel (store.sub! st :pitch-panel)]
    (if panel.grid-lines?
        (vdom.h :div {:attrs {:class "absolute inset-0 z-40 pointer-events-none opacity-20 select-none"}}
                [(vdom.h :div {:attrs {:class (.. "h-full grid grid-cols-12 gap-x-8 " atoms.grid.edge)}}
                         (icollect [_ _ (ipairs (fcollect [_ 1 12] 1))]
                           (vdom.h :div {:attrs {:class "border-l border-r border-content/60"}} [])))])
        nil)))

;; ── the root ─────────────────────────────────────────────────────
;; frame (flex row): page (flex-1) + rail (shrink-0 when open, fixed
;; out of flow when closed). Page layers: slides z-10 < chrome z-50 <
;; grain z-70 < cursor z-10000. Nothing overlaps; every layer is a
;; named slot (R2).

(fn view-root [st]
  (let [panel (store.sub! st :pitch-panel)]
    (vdom.h :div {:attrs {:class "h-screen w-screen overflow-hidden bg-base text-content font-sans antialiased"}}
            [(vdom.h :div {:attrs {:class "relative flex h-full w-full"}}
                     [(vdom.h :div {:attrs {:class "relative flex-1 h-full overflow-hidden"}}
                              [(slide-stack st)
                               (grid-overlay st)
                               (apply-chrome (molecules.nav-bar st) :nav)
                               (apply-chrome (molecules.progress-bar st) :progress)
                               (apply-chrome (molecules.slide-counter st) :counter)
                               (apply-chrome (console-bar st) :console)
                               (vdom.h :canvas {:attrs {:data-canvas "grain"
                                                        :class "absolute inset-0 z-[70] w-full h-full pointer-events-none opacity-25 mix-blend-overlay"}}
                                       [])
                               (cursor.cursor-layer)])
                      (molecules.review-panel st)])])))

;; ── render & diff ────────────────────────────────────────────────
(fn render! []
  (let [tree (view-root state.st)
        ops (if state.prev (vdom.diff state.prev tree)
                [{:op :insert :path [] :index 1 :node tree}])]
    (set state.prev tree)
    (when (> (length ops) 0)
      (host.host-call :apply-ops {:ops ops}))))

;; ── the grain — packed bytes, not JSON ───────────────────────────
;; A texture frame is 147k pixels; per-number JSON would choke the
;; frame budget. The host accepts the raw byte string over a second
;; cfunction seam, so the blit stays cheap.
(fn pack-pixels [px]
  (local parts [])
  (local n (length px))
  (var i 1)
  (while (<= i n)
    (table.insert parts (string.char (table.unpack px i (math.min (+ i 4095) n))))
    (set i (+ i 4096)))
  (table.concat parts))

(fn texture-paint! []
  (when _G.__host_texture
    (_G.__host_texture (pack-pixels (texture.frame-pixels (seed.next-int))))))

;; ── the frame loop — host events in, host ops out ────────────────
(fn handle-events! [ops]
  (each [_ op (ipairs ops)]
    (let [id (. op 1) arg (. op 2)]
      (if (= id :pointer)
          (do (set state.pointer.x (. arg :x))
              (set state.pointer.y (. arg :y))
              (set state.pointer.hover? (and arg arg.hover?)))
          (= id :wheel)
          (store.dispatch! state.st (if (> arg 0) [:carousel/next] [:carousel/prev]))
          (= id :key)
          (if (= arg "ArrowRight") (store.dispatch! state.st [:carousel/next])
              (= arg "ArrowLeft") (store.dispatch! state.st [:carousel/prev])
              (= arg " ") (store.dispatch! state.st [:audio/toggle]))
          (= id :resize)
          (do (set state.viewport {:w (. arg :w) :h (. arg :h) :dpr (. arg :dpr)})
              (set state.rects (layout.chrome-rects state.viewport)))
          (= id :ui)
          (store.dispatch! state.st [(restore-key (. arg 1))
                                     (restore-key (. arg 2))])))))

(fn pump! [t]
  (let [dt (if state.last-t (math.min 0.1 (math.max 0.0001 (- t state.last-t))) 0.016)]
    (set state.last-t t)
    (let [ops (host.pump! t)]
      (handle-events! ops)
      (store.advance! state.st dt)
      (render!)
      (set state.frame (+ state.frame 1))
      (let [panel (store.sub! state.st :pitch-panel)
            gain (if (and panel.animations? (not state.reduced-motion)) 1.0 0.0)]
        (set state.nodes (cursor.chain-step state.nodes state.pointer dt gain))
        (host.host-call :cursor state.nodes))
      (when (= (store.sub! state.st :active-slide) :visualizer)
        (let [spec (audio.spectrum!)
              theme (store.sub! state.st :theme)
              char-w layout.mono-font.char-w
              cols (math.max 40 (math.floor (/ state.viewport.w char-w)))
              rows (math.max 20 (math.floor (/ state.viewport.h layout.mono-font.char-h)))]
          (host.host-call :canvas-visualizer (visualizer.frame-data spec theme cols rows char-w))))
      (when (and (= (% state.frame 60) 0) (not state.reduced-motion))
        (texture-paint!)))))

;; ── the seam to the JS host ──────────────────────────────────────
;; The JS side registers __host_call / __host_pump / __host_texture
;; as Lua globals before this bundle runs; the bridge stays JSON
;; strings both ways, exactly like the fake host in the tests.
(fn install-js-host! []
  (when _G.__host_call
    (host.install!
     (fn [name args]
       (let [payload (_G.__host_call (tostring name) (json.encode args))]
         (if (= (type payload) :string) payload nil)))
     (fn [t]
       (let [payload (_G.__host_pump (tostring t))]
         (if (= (type payload) :string) payload nil))))))

;; ── boot ─────────────────────────────────────────────────────────
(events.reg-fx! state.st)
(events.reg-events! state.st)
(subs.reg-subs! state.st)
(install-js-host!)

(when _G.__host_call
  (store.dispatch! state.st :initialize-db)
  (store.process! state.st)
  (set state.viewport (or (host.host-call :viewport) state.viewport))
  (set state.rects (layout.chrome-rects state.viewport))
  (let [media (host.host-call :media)]
    (set state.reduced-motion (and media media.prefers-reduced-motion)))
  (seed.reset! 0x2F6E2B1)
  (render!)
  (texture-paint!)
  (set _G.deck_pump pump!))

{: slide-builders : view-root : render! : pump! : handle-events! : texture-paint!
 : state}
