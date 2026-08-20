;; pump.fnl — the frame, as a loop body
;;
;; The browser loop in three moves: drain host events into the store,
;; advance the clock, then ask the host to render what changed. The
;; pointer trail and the void canvas are driven here too — both are
;; deterministic functions of (state, events, dt), so the exact frames
;; the browser paints are provable headless against the fakedom host.

(local store (require :untiljapan.store))
(local host (require :untiljapan.host))
(local vdom (require :untiljapan.vdom))
(local core (require :untiljapan.core))
(local cursor (require :untiljapan.cursor))
(local audio (require :untiljapan.audio))
(local visualizer (require :untiljapan.slides.visualizer))

(local char-w 7.2)
(local char-h 14)

;; module-level pointer memory: the leader starts off-screen; the
;; chain settles toward it until the first real event arrives
(local pointer {:x -100 :y -100 :hover? false})
(local nodes {})

;; the last projected tree; nil until the first frame, so the first
;; frame is a mount op instead of a diff
(var tree nil)

;; ── event translation — host vocabulary → store vocabulary ──────
(fn translate [st ev]
  (case ev
    ["ui" ids] (let [id (. ids 1)]
                 (if (>= (length ids) 2)
                     (store.dispatch! st [id (. ids 2)])
                     (store.dispatch! st id)))
    ["key" key] (case key
                  "ArrowRight" (store.dispatch! st [:carousel/next {:at st.clock}])
                  "ArrowLeft" (store.dispatch! st [:carousel/prev {:at st.clock}])
                  " " (store.dispatch! st [:carousel/next {:at st.clock}])
                  _ nil)
    ["wheel" dir] (if (> dir 0)
                      (store.dispatch! st [:carousel/next {:at st.clock}])
                      (store.dispatch! st [:carousel/prev {:at st.clock}]))
    ["pointer" p] (do (set pointer.x p.x)
                      (set pointer.y p.y)
                      (set pointer.hover? (if (= nil p.hover) false p.hover)))
    _ nil))

;; ── the void — painted while it is the active slide ─────────────
(fn draw-visualizer [st]
  (when (= (store.sub! st :active-slide) :visualizer)
    (let [v (host.host-call :viewport)
          cols (math.max 40 (math.floor (/ v.w char-w)))
          rows (math.max 24 (math.floor (/ v.h char-h)))
          theme (store.sub! st :theme)]
      (host.host-call :canvas-visualizer
                      (visualizer.frame-data (audio.spectrum!) theme cols rows char-w)))))

;; ── the render — project, diff, hand the patch to the host ──────
(fn render [st]
  (let [next (core.app st)
        ops (if tree
                (vdom.diff tree next)
                [{:op :replace :path [] :index 1 :node next}])]
    (set tree next)
    (when (> (length ops) 0)
      (host.host-call :apply-ops {:ops ops}))))

;; ── the frame ────────────────────────────────────────────────────
(fn frame [st dt events]
  (each [_ ev (ipairs (or events []))]
    (translate st ev))
  (store.advance! st dt)
  (let [next (cursor.chain-step nodes pointer dt 1.0)]
    (each [id n (pairs next)] (tset nodes id n))
    (host.host-call :cursor nodes))
  (render st)
  (draw-visualizer st)
  st)

{: frame : translate : render : draw-visualizer : char-w : char-h : pointer : nodes}
