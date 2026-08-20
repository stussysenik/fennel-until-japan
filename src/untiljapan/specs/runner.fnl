;; runner.fnl — the unit gate
;;
;; The same Fengari VM the browser uses runs this suite headless in
;; Node (scripts/test.mjs). Groups map to charter requirements:
;;
;;   R3/R5  atoms — roman numerals, glyph ticks, settle primitive
;;   R6     deck — transition machine, neighbor table, chrome slots
;;   R2     layout — simplex, equalities, chrome-rects no-overlap
;;   R6     store — clock, dispatch-later, loop guard
;;   bridge json/host/fakedom/vdom — the projection layer

(local mini (require :untiljapan.specs.mini-test))
(local atoms (require :untiljapan.atoms))
(local deck (require :untiljapan.deck))
(local layout (require :untiljapan.layout))
(local store (require :untiljapan.store))
(local json (require :untiljapan.json))
(local vdom (require :untiljapan.vdom))
(local host (require :untiljapan.host))
(local fakedom (require :untiljapan.fakedom))
(local audio (require :untiljapan.audio))
(local texture (require :untiljapan.texture))
(local cursor (require :untiljapan.cursor))
(local palette (require :untiljapan.palette))
(local util (require :untiljapan.util))
(local fold (require :untiljapan.fold))
(local events (require :untiljapan.events))
(local subs (require :untiljapan.subs))
(local core (require :untiljapan.core))
(local pump (require :untiljapan.pump))

(local tests [])
(fn deftest [name f]
  (table.insert tests {:name name :f f}))

;; ── R3 · R5 — numerals and glyphs ────────────────────────────────
(deftest :roman-numerals
        (fn []
          (each [_ pair (ipairs [[1 "I"] [4 "IV"] [9 "IX"] [40 "XL"] [90 "XC"]
                                 [100 "C"] [142 "CXLII"] [8 "VIII"] [7 "VII"]
                                 [6 "VI"] [2024 "MMXXIV"] [2023 "MMXXIII"]
                                 [2021 "MMXXI"] [0 ""]])]
            (mini.is= (. pair 2) (atoms.roman (. pair 1)) (. pair 1)))))

(deftest :glyph-counts
        (fn []
          (mini.is= "▮▮▯▯" (atoms.ticks 2 4))
          (mini.is= "▯▯▯▯" (atoms.ticks 0 4))
          (mini.is= "◉◉◯" (atoms.cells 2 3))
          (mini.is= "aaa" (atoms.str-repeat "a" 3))))

;; ── R5 — one deterministic easing primitive ──────────────────────
(deftest :settle-converges
        (fn []
          (mini.is-true (> (deck.settle 0 10 1 0.5) (deck.settle 0 10 1 0.05))
                        :larger-lambda-pulls-closer)
          (let [two-frames (deck.settle (deck.settle 0 10 1 0.1) 10 1 0.1)
                one-frame (deck.settle 0 10 1 0.2)]
            (mini.approx=? one-frame two-frames 1e-9 :framerate-independence))
          (mini.is-true (<= (deck.settle 0 10 1 5) 10) :never-overshoots)))

;; ── R6 — the transition machine has no impossible states ─────────
(deftest :navigation-guard
        (fn []
          (mini.is-true (deck.can-navigate? :hero :idle :music))
          (mini.is-true (not (deck.can-navigate? :hero :idle :hero)))
          (mini.is-true (not (deck.can-navigate? :hero :switching :music)))
          (mini.is-true (not (deck.can-navigate? :hero :resolving :music)))))

(deftest :neighbor-index-clamps
        (fn []
          (let [slides [{:id :hero} {:id :music} {:id :newsletter} {:id :visualizer}]]
            (mini.is= 1 (deck.neighbor-index slides :hero 1) :forward)
            (mini.is= 3 (deck.neighbor-index slides :visualizer 1) :clamps-end)
            (mini.is= 0 (deck.neighbor-index slides :hero -1) :clamps-start)
            (mini.is= 1 (deck.neighbor-index slides :void 1) :unknown-resolves-first))))

(deftest :chrome-slot-contract
        (fn []
          (let [slots [{:id :nav :row :top :start 1 :end 13}
                       {:id :counter :row :bottom :start 1 :end 3}
                       {:id :chrome-cell :row :bottom :start 3 :end 10}
                       {:id :hud :row :bottom :start 10 :end 13}]
                bottom (icollect [_ s (ipairs slots)] (when (= s.row :bottom) s))]
            (mini.is-true (deck.valid-chrome? slots) :no-collisions)
            (mini.is= 0 (length (deck.chrome-collisions slots)) :collision-list-empty)
            (mini.is-true (not (deck.slot-overlap? (. bottom 1) (. bottom 2)))
                          :counter-and-cell-apart)
            (mini.is-true (accumulate [ok true _ s (ipairs slots)]
                            (and ok (and (>= s.start 1) (<= s.end 13))))
                          :slots-inside-frame))))

;; ── R2 — the solver: no element overlaps another ─────────────────
(deftest :simplex-solves-lp
        (fn []
          (let [sol (layout.simplex {:vars ["x" "y"]
                                     :constraints [{:coefs [1 0] :b 2 :op ">="}
                                                   {:coefs [0 1] :b 3 :op ">="}]
                                     :objective [1 1]})]
            (mini.is-true sol.ok :feasible)
            (mini.approx=? 5 sol.opt 1e-6 :optimal)
            (mini.approx=? 2 (. sol.values "x") 1e-6 :x=2)
            (mini.approx=? 3 (. sol.values "y") 1e-6 :y=3))))

(deftest :solve-equalities-system
        (fn []
          (let [sol (layout.solve-equalities
                     [{:coefs [1 1] :b 10} {:coefs [1 -1] :b 2}])]
            (mini.approx=? 6 (. sol 1) 1e-9 :x=6)
            (mini.approx=? 4 (. sol 2) 1e-9 :y=4))))

(deftest :chrome-rects-no-overlap
        (fn []
          (let [sol (layout.chrome-rects {:w 1440 :h 900})]
            (mini.is-true sol.ok :feasible-at-1440)
            (mini.is-true (layout.no-overlaps? sol.rects) :no-overlaps)
            (mini.is-true (accumulate [ok true _ r (ipairs sol.rects)]
                            (and ok (layout.rect-in-viewport? r 1440 900)))
                          :inside-viewport)
            (mini.approx=? 240 sol.counter-w 1e-6 :counter-minimized)
            (let [counter (. sol.rects 2)
                  progress (. sol.rects 4)]
              (mini.is-true (<= (+ counter.y counter.h) progress.y)
                            :counter-ends-above-progress)))))

(deftest :chrome-rects-fallback
        (fn []
          (mini.is-true (not (. (layout.chrome-rects {:w 600 :h 900}) :ok))
                        :infeasible-falls-back)))

(deftest :grid-12-geometry
        (fn []
          (let [cols (layout.grid-12 {:x0 80 :x1 1360 :gap 24})]
            (mini.is= 12 (length cols) :twelve-columns)
            (mini.approx=? 80 (. (. cols 1) :start) 1e-9 :first-starts-at-edge)
            (mini.approx=? 1360 (. (. cols 12) :end) 1e-9 :last-ends-at-edge))))

(deftest :measure-text-deterministic
        (fn []
          (let [m (layout.measure-text "hello")]
            (mini.is= 5 m.chars :char-count)
            (mini.approx=? (* 5 7.2) m.w 1e-9 :mono-width))))

;; ── R6 — the store: one clock, deterministic dispatch-later ──────
;; dispatch-later speaks milliseconds; the clock is seconds
;; (pump t = performance.now()/1000). The seam converts, so a 1000ms
;; event fires at clock 1.0 — "at t=0.999 nothing, at t=1.001 it
;; fired", asserted in wall-clock terms.
(deftest :store-dispatch-later
        (fn []
          (let [st (-> (store.create-store)
                       (store.set-db! {:boom? false})
                       (store.reg-event! :boom (fn [db _] (tset db :boom? true) db))
                       (store.reg-event! :later (fn [db _]
                                                  {:dispatch-later [{:ms 1000 :dispatch [:boom]}]}))
                       (store.dispatch! :later))]
            (store.process! st)
            (mini.is-true (not st.db.boom?) :not-yet)
            (store.advance! st 0.999)
            (mini.is-true (not st.db.boom?) :still-not-yet)
            (store.advance! st 0.001)
            (mini.is-true st.db.boom? :fired-at-one-second)
            (mini.approx=? 1.0 st.clock 1e-9 :clock-advanced-only-by-advance!))))

(deftest :store-zero-ms-drains-same-pass
        (fn []
          (let [st (-> (store.create-store)
                       (store.set-db! {:n 0})
                       (store.reg-event! :inc (fn [db _] (tset db :n (+ db.n 1)) db))
                       (store.reg-event! :kick (fn [_ _] {:dispatch [:inc]}))
                       (store.dispatch! :kick))]
            (store.process! st)
            (mini.is= 1 st.db.n :drained)
            (mini.is= 0 (length st.queue) :queue-empty))))

(deftest :store-loop-guard
        (fn []
          (let [st (-> (store.create-store)
                       (store.set-db! {})
                       (store.reg-event! :loop (fn [_ _] {:dispatch [:loop]}))
                       (store.dispatch! :loop))]
            (let [(ok? err) (pcall (fn [] (store.process! st)))]
              (mini.is-true (not ok?) :guard-tripped)
              (mini.is-true (not= nil (string.find (tostring err) "loop guard"))
                            :fails-loudly)))))

;; ── R5 · R6 — the fold: arrival choreography, pure ───────────────
;; The missing layer: from commit to rest, the departing spread
;; folds away over a crease and the arriving spread unfolds from it.
;; Pure function of (transition, clock) — same clock, same frame,
;; forever. Windows come from deck.transition-windows, the one
;; source the events and the fold share.

(deftest :fold-at-rest
        (fn []
          (mini.is= 0 (length (fold.poses {:status :idle} 5.0))
                    :no-poses-at-rest)
          (mini.is= nil (fold.pose-for {:status :idle} :hero 5.0)
                    :no-pose-for-slides)
          (mini.is= nil (fold.pose-for {:status :switching :from :hero
                                        :to :music :dir 1 :started-at nil}
                                       5.0)
                    :unstamped-navigation-folds-nothing)))

(deftest :fold-switching-out
        (fn []
          (let [tr {:status :switching :from :hero :to :music :dir 1
                    :started-at 10.0}
                t0 (fold.pose-for tr :hero 10.0)
                mid (fold.pose-for tr :hero 10.3)
                fin (fold.pose-for tr :hero 10.75)]
            (mini.is-true t0 :pose-begins-immediately)
            (mini.approx=? 0.0 t0.angle 1e-9 :starts-flat)
            (mini.approx=? 1.0 t0.opacity 1e-9 :fully-visible)
            (mini.approx=? (* -1.0 fold.fold-angle
                              (fold.t-of 0.3 fold.lam-out))
                           mid.angle 1e-9 :settle-angle)
            (mini.is-true (< mid.angle t0.angle) :angle-decreases)
            (mini.is-true (< mid.opacity t0.opacity) :opacity-decreases)
            (mini.approx=? (* -1.0 fold.fold-angle
                              (fold.t-of 0.75 fold.lam-out))
                           fin.angle 1e-6 :converges-at-window)
            (mini.is-true (< (math.abs fin.angle) 84.5) :bounded)
            (mini.is-true (< fin.opacity 0.08) :near-invisible)
            (mini.is-true (not= nil (string.find t0.style "right center"))
                          :forward-crease-is-right)
            (mini.is-true (not= nil (string.find t0.style "rotateY"))
                          :style-carries-the-fold))))

(deftest :fold-waiting-page
        (fn []
          (let [tr {:status :switching :from :hero :to :music :dir 1
                    :started-at 10.0}
                wait (fold.pose-for tr :music 10.0)
                gone (fold.pose-for tr :visualizer 10.0)]
            (mini.is-true wait :next-page-waits-at-the-crease)
            (mini.approx=? fold.fold-angle wait.angle 1e-9 :edge-on)
            (mini.approx=? fold.peek-opacity wait.opacity 1e-9 :barely-there)
            (mini.is= nil gone :uninvolved-slides-are-untouched))))

(deftest :fold-resolving-in
        (fn []
          (let [tr {:status :resolving :from :hero :to :music :dir 1
                    :started-at 10.0}
                t0 (fold.pose-for tr :music 10.751)
                fin (fold.pose-for tr :music 11.201)
                left (fold.pose-for tr :hero 10.751)]
            (mini.is-true t0 :unfold-begins-at-resolve)
            (mini.approx=? (* fold.fold-angle (- 1.0 (fold.t-of 0.001 fold.lam-in)))
                           t0.angle 1e-6 :still-nearly-folded)
            (mini.approx=? (fold.t-of 0.001 fold.lam-in) t0.opacity 1e-6
                           :opacity-tracks-progress)
            (mini.approx=? (* fold.fold-angle (- 1.0 (fold.t-of 0.451 fold.lam-in)))
                           fin.angle 1e-6 :converges-at-window)
            (mini.is-true (< fin.angle 2.0) :lies-flat)
            (mini.is-true (> fin.opacity 0.98) :fully-arrived)
            (mini.is= nil left :departed-slide-sits-out))))

(deftest :fold-direction-mirrors
        (fn []
          (let [fwd (fold.pose-for {:status :switching :from :music
                                    :to :hero :dir -1 :started-at 5.0}
                                   :music 5.75)
                bwd-angle (* fold.fold-angle (fold.t-of 0.75 fold.lam-out))]
            (mini.is-true fwd :backward-fold-poses)
            (mini.approx=? bwd-angle fwd.angle 1e-6 :mirrored-angle)
            (mini.is-true (not= nil (string.find fwd.style "left center"))
                          :backward-crease-is-left))))

(deftest :fold-monotone-and-bounded
        (fn []
          (let [tr {:status :switching :from :hero :to :music :dir 1
                    :started-at 0.0}]
            (var prev 0.0)
            (for [i 1 60]
              (let [p (fold.pose-for tr :hero (/ i 80.0))]
                (mini.is-true (>= prev p.angle) :never-reverses)
                (mini.is-true (>= 0.0 p.angle) :never-overshoots-angle)
                (mini.is-true (>= 1.0 p.opacity) :never-overshoots-opacity)
                (set prev p.angle))))))

(deftest :fold-windows-match-machine
        (fn []
          (mini.approx=? 0.750 deck.transition-windows.out 1e-9 :out-window)
          (mini.approx=? 0.450 deck.transition-windows.in 1e-9 :in-window)
          (let [slides [{:id :hero} {:id :music} {:id :newsletter} {:id :visualizer}]]
            (mini.is= 1 (deck.fold-dir slides :hero :music) :forward)
            (mini.is= 1 (deck.fold-dir slides :hero :visualizer) :skip-forward)
            (mini.is= -1 (deck.fold-dir slides :visualizer :hero) :backward)
            (mini.is= -1 (deck.fold-dir slides :music :hero) :back-one)
            (mini.is= 1 (deck.fold-dir slides :void :music) :unknown-resolves-first))))

;; ── R6 — the real machine, exact frames ──────────────────────────
;; The registries the browser uses, driven by the same store, with
;; the fake host installed: a wheel event at t=0 commits a fold, the
;; clock carries it through both windows, and every frame's pose is
;; asserted — "at t=0.749 nothing more, at t=0.751 the machine
;; resolves", in wall-clock terms (THESIS §2.3).

(deftest :machine-transition-timeline
        (fn []
          (let [fake (fakedom.create)]
            (fakedom.install! fake)
            (let [st (-> (store.create-store)
                         (events.reg-fx!)
                         (events.reg-events!)
                         (subs.reg-subs!))]
              (store.dispatch! st :initialize-db)
              (store.process! st)
              (mini.is= :hero st.db.active-slide :boots-on-hero)
              (store.dispatch! st [:carousel/go-to {:id :music :at 0.0}])
              (store.process! st)
              (mini.is= :switching (util.get-in st.db [:transition :status])
                        :enters-switching)
              (let [p (fold.pose-for (store.sub! st :transition) :hero st.clock)]
                (mini.is-true p :fold-starts-immediately)
                (mini.approx=? 0.0 p.angle 1e-9 :starts-flat))
              (store.advance! st 0.374)
              (let [p (fold.pose-for (store.sub! st :transition) :hero st.clock)]
                (mini.is-true (< p.angle -60.0) :fold-advances)
                (mini.is-true (< p.opacity 0.5) :dimming))
              (store.advance! st 0.377)
              (mini.is= :music st.db.active-slide :resolves-at-751ms)
              (mini.is= :resolving (util.get-in st.db [:transition :status])
                        :enters-resolving)
              (let [p (fold.pose-for (store.sub! st :transition) :music st.clock)]
                (mini.is-true p :unfold-begins)
                (mini.is-true (< p.angle 84.0) :leaves-the-crease))
              (store.advance! st 0.451)
              (mini.is= :idle (util.get-in st.db [:transition :status])
                        :finishes-at-1201ms)
              (mini.is= 0 (length (fold.poses (store.sub! st :transition)
                                              st.clock))
                        :no-poses-at-rest)
              (mini.is-true (> (fakedom.log-count fake :audio-switch) 0)
                            :switch-sound-requested)))))

;; ── bridge — json · host · fakedom ───────────────────────────────
(deftest :json-roundtrip
        (fn []
          (let [data {:ok true :data {:w 1440 :h 900 :dpr 2} :tags ["a" "b"]}]
            (mini.is= data (json.decode (json.encode data)) :nested-roundtrip))
          (mini.is= "line\nbreak" (json.decode "\"line\\nbreak\"") :escapes)
          (mini.is= 42 (json.decode "42") :number)
          (mini.is= 2 (. (json.decode "{\"a\":{\"b\":2}}") :a :b) :nested-access)))

(deftest :fakedom-host-bridge
        (fn []
          (let [fake (fakedom.create)]
            (fakedom.install! fake)
            (mini.is= {:w 1440 :h 900 :dpr 2}
                      (host.host-call :viewport)
                      :viewport-json-bridge)
            (mini.is-true (> (fakedom.log-count fake :viewport) 0) :logged)
            (mini.is= [] (fakedom.last-args fake :viewport) :last-args)
            (mini.is= [] (host.pump! 0.016) :pump-returns-no-ops)
            (mini.approx=? 0.016 fake.clock 1e-9 :clock-advanced-by-pump))))

;; ── projection — vdom ────────────────────────────────────────────
(deftest :vdom-to-string
        (fn []
          (mini.is= "<div class=\"flex\"><span class=\"text-xs\">hello &lt;&amp;&gt;</span></div>"
                    (vdom.to-string (vdom.h "div" {:attrs {:class "flex"}}
                                             [(vdom.h "span" {:attrs {:class "text-xs"}}
                                                       "hello <&>")]))
                    :golden-html)))

(deftest :vdom-diff
        (fn []
          (let [tree (vdom.h "div" {:attrs {:class "a"}}
                             [(vdom.h "span" {:attrs {:class "b"}} "x")])
                same (vdom.h "div" {:attrs {:class "a"}}
                             [(vdom.h "span" {:attrs {:class "b"}} "x")])
                text-changed (vdom.h "div" {:attrs {:class "a"}}
                                     [(vdom.h "span" {:attrs {:class "b"}} "y")])
                attrs-changed (vdom.h "div" {:attrs {:class "z"}}
                                      [(vdom.h "span" {:attrs {:class "b"}} "x")])]
            (mini.is= 0 (length (vdom.diff tree same)) :no-op)
            (let [ops (vdom.diff tree text-changed)]
              (mini.is= 1 (length ops) :one-op)
              (mini.is= :set-text (. (. ops 1) :op) :set-text-op)
              (mini.is= "y" (. (. ops 1) :text) :text-payload))
            (let [ops (vdom.diff tree attrs-changed)]
              (mini.is= 1 (length ops) :one-op)
              (mini.is= :set-attrs (. (. ops 1) :op) :set-attrs-op)))))

(deftest :vdom-diff-tolerates-holes
        (fn []
          ;; conditional vdom children may leave nil holes; the diff
          ;; must skip (nil, nil) pairs and still see real changes
          (let [with-gap (vdom.h "div" {}
                                 [(vdom.h "span" {} "x")
                                  nil
                                  (vdom.h "span" {} "y")])
                filled (vdom.h "div" {}
                               [(vdom.h "span" {} "x")
                                (vdom.h "span" {} "z")
                                (vdom.h "span" {} "y")])
                gap-again (vdom.h "div" {}
                                  [(vdom.h "span" {} "x")
                                   nil
                                   (vdom.h "span" {} "y")])]
            (mini.is-true (pcall (fn [] (vdom.diff with-gap filled)))
                          :filled-no-crash)
            (mini.is-true (pcall (fn [] (vdom.diff filled with-gap)))
                          :gapped-no-crash)
            (mini.is= 0 (length (vdom.diff with-gap gap-again))
                      :identical-holes-no-op)
            (let [ops (vdom.diff with-gap filled)]
              (mini.is= 1 (length ops) :one-insert)
              (mini.is= :insert (. (. ops 1) :op) :insert-op)
              (mini.is= "z" (. (. ops 1) :node :children 1) :inserted-text)))))

;; ── UI layers — pointer memory, grain, signal (pure parts) ───────
(deftest :cursor-chain-converges
        (fn []
          (let [nodes {}
                pointer {:x 400 :y 300 :hover? false}
                frame (cursor.chain-step nodes pointer 0.016 1.0)]
            (mini.is= 400 (. (. frame :leader) :x) :leader-is-pointer)
            (mini.is= 300 (. (. frame :leader) :y) :leader-is-pointer-y)
            (mini.is-true (< (math.abs (- 400 (. (. frame :halo) :x)))
                             (math.abs (- 400 (. (. frame :m1) :x))))
                          :halo-ahead-of-m1)
            (mini.is-true (< (math.abs (- 400 (. (. frame :m1) :x)))
                             (math.abs (- 400 (. (. frame :m6) :x))))
                          :decay-order)
            (mini.is= 8 (length cursor.pointer-memory) :eight-nodes))))

(deftest :cursor-hover-focus
        (fn []
          (let [frame (cursor.chain-step {} {:x 100 :y 100 :hover? true} 0.016 1.0)]
            (mini.is= 1.6 (. (. frame :leader) :scale) :leader-focus)
            (mini.is= 0.5 (. (. frame :halo) :scale) :halo-shrinks))))

(deftest :texture-deterministic
        (fn []
          (mini.is= 256 texture.w :width)
          (mini.is= 144 texture.h :height)
          (let [a (texture.frame-pixels 0x2F6E2B1)
                b (texture.frame-pixels 0x2F6E2B1)]
            (mini.is= a b :same-seed-same-frame))
          (let [seed 0x2F6E2B1
                state (texture.lcg-next seed)
                next (texture.lcg-next state)]
            (mini.is-true (not= state seed) :lcg-advances))
          (let [vig (texture.vignette)]
            (mini.is= 144 (length vig) :vignette-rows)
            (mini.is= 256 (length (. vig 1)) :vignette-cols))))

(deftest :audio-bands-reducer
        (fn []
          (let [data (fcollect [i 1 1024] (if (< i 100) 200 0))
                spec (audio.bands-from data)]
            (mini.is= 48 (length spec.bands) :forty-eight-bands)
            (mini.is-true (> (. spec.bands 1) (. spec.bands 40)) :bass-forward)
            (mini.is-true (>= 1.0 (. spec.bands 1)) :normalized))))

(deftest :audio-mock-deterministic
        (fn []
          (mini.is= 48 audio.band-count :band-count)
          (let [a (audio.mock-spectrum! 42.0)
                b (audio.mock-spectrum! 42.0)]
            (mini.is= a.bass b.bass :same-time-same-signal)
            (mini.is-true (>= 1.0 a.bass) :bass-normalized))))

(deftest :palette-accent
        (fn []
          (let [fake (fakedom.create)]
            (fakedom.install! fake)
            (mini.is= "168, 85, 247" (palette.accent-rgb) :from-host)
            (palette.invalidate!)
            (mini.is= "168, 85, 247" (palette.accent-rgb) :re-read))))

;; ── the whole deck, projected ────────────────────────────────────
(deftest :app-golden-projection
        (fn []
          (let [st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)
                html (vdom.to-string (core.app st))]
            (mini.is-true (string.find html "data-slide=\"hero\"" 1 true) :active-slide-renders)
            (mini.is-true (string.find html "untiljapan") :masthead-copy)
            (mini.is-true (string.find html "distribution: INTERSCOPE · UMG ◉") :distribution-copy)
            (mini.is-true (string.find html "I / LP") :nav-link-one)
            (mini.is-true (string.find html "UJ-LP-HERO" 1 true) :console-tag)
            (mini.is-true (string.find html "REC") :rec-indicator)
            (mini.is-true (string.find html "RMX") :remix-button)
            (mini.is-true (string.find html "▶") :play-button-idle)
            (mini.is-true (string.find html "Review") :rail-tab)
            (mini.is-true (string.find html "fixed right-0" 1 true) :rail-closed-slot)
            (mini.is-true (string.find html "data-node" 1 true) :cursor-layer)
            (mini.is-true (not (string.find html "The Void")) :only-active-slide-renders)
            (mini.is-true (not (string.find html "I / UJ-CATALOG" 1 true)) :catalog-hidden))))

(deftest :app-navigates-and-mutates
        (fn []
          (let [st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)
                _ (store.dispatch! st [:carousel/next])
                _ (store.process! st)
                _ (store.advance! st 0.75)
                _ (store.process! st)
                _ (store.advance! st 0.45)
                _ (store.process! st)
                html (vdom.to-string (core.app st))]
            (mini.is-true (string.find html "data-slide=\"music\"" 1 true) :navigated-to-catalog)
            (mini.is-true (string.find html "I / UJ-CATALOG" 1 true) :catalog-heading)
            (mini.is-true (string.find html "dogfood") :featured-album)
            (mini.is-true (string.find html "Listen ↗") :album-cta)
            (mini.is-true (string.find html "II / IV" 1 true) :counter-advanced)
            (mini.is-true (not (string.find html "untiljapan")) :masthead-gone))
          (let [st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)
                _ (store.dispatch! st [:theme/toggle])
                _ (store.process! st)
                html (vdom.to-string (core.app st))]
            (mini.is-true (string.find html ">Dark<" 1 true) :theme-toggle-visible)
            (mini.is-true (not (string.find html ">Light<" 1 true)) :light-inactive))))

(deftest :newsletter-flow-projects
        (fn []
          (let [st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)
                _ (store.dispatch! st [:carousel/next])
                _ (store.process! st)
                _ (store.advance! st 0.75)
                _ (store.process! st)
                _ (store.advance! st 0.45)
                _ (store.process! st)
                _ (store.dispatch! st [:carousel/next])
                _ (store.process! st)
                _ (store.advance! st 0.75)
                _ (store.process! st)
                _ (store.advance! st 0.45)
                _ (store.process! st)
                _ (store.dispatch! st [:newsletter/email-changed "a@b.c"])
                _ (store.process! st)
                _ (store.dispatch! st [:newsletter/submit])
                _ (store.process! st)
                _ (store.advance! st 1.0)
                _ (store.process! st)
                html (vdom.to-string (core.app st))]
            (mini.is-true (string.find html "data-slide=\"newsletter\"" 1 true) :transmission-slide)
            (mini.is-true (string.find html "ようこそ // CONNECTED") :connected-copy)
            (mini.is-true (string.find html "AGAIN") :again-button)
            (mini.is-true (not (string.find html "ENTER")) :form-replaced))))

(deftest :pump-translates-host-events
        (fn []
          (let [fake (fakedom.create)
                _ (fakedom.install! fake)
                st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)]
            (pump.frame st 0.016 [["key" "ArrowRight"]])
            (store.advance! st 0.75)
            (store.process! st)
            (store.advance! st 0.45)
            (store.process! st)
            (let [html (vdom.to-string (core.app st))]
              (mini.is-true (string.find html "data-slide=\"music\"" 1 true) :arrow-key-advances))
            (mini.is-true (> (fakedom.log-count fake :cursor) 0) :cursor-trail-asked)
            (mini.is-true (> (fakedom.log-count fake :apply-ops) 0) :diff-applied))))

(deftest :pump-routes-ui-events
        (fn []
          (let [fake (fakedom.create)
                _ (fakedom.install! fake)
                st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)]
            (pump.frame st 0.016 [["ui" ["newsletter/email-changed" "a@b.c"]]])
            (pump.frame st 0.016 [["ui" ["newsletter/submit"]]])
            (store.advance! st 1.0)
            (store.process! st)
            (let [nl (store.sub! st :newsletter)]
              (mini.is= "a@b.c" nl.email :ui-change-reaches-store)
              (mini.is= :success nl.status :ui-submit-reaches-store)))))

(deftest :pump-draws-the-void
        (fn []
          (let [fake (fakedom.create)
                _ (fakedom.install! fake)
                st (store.create-store)
                _ (events.reg-fx! st)
                _ (events.reg-events! st)
                _ (subs.reg-subs! st)
                _ (store.dispatch! st [:initialize-db])
                _ (store.process! st)
                _ (store.dispatch! st [:set-active-slide :visualizer])
                _ (store.process! st)
                _ (pump.frame st 0.016 [["wheel" 1]])
                frame (. (fakedom.last-args fake :canvas-visualizer) 1)]
            (mini.is-true (not= nil frame) :void-painted)
            (mini.is-true (> (length frame.rows) 3) :void-rows)
            (mini.is-true (not= nil frame.cells) :void-cells))))

(mini.run-suite tests)
(mini.summary)