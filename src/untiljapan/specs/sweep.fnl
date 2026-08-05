;; sweep.fnl — R2 viewport matrix (run by scripts/sweep.mjs on Fengari)
;; Feasible viewports: chrome rects solve with no overlaps, all rects
;; inside the frame. Infeasible viewports: {:ok false} — the CSS
;; fallback path. Prints a verdict line the sweep driver parses; exit
;; code comes from the driver, not the suite.

(local layout (require :untiljapan.layout))
(local mini (require :untiljapan.specs.mini-test))

(local viewports
       [[1920 1080] [1440 900] [1280 800] [1024 768]
        [768 1024] [600 900] [390 844] [320 568] [360 640]])

(var feasible 0)
(var infeasible 0)
(var failures 0)

(each [_ vp (ipairs viewports)]
  (let [w (. vp 1) h (. vp 2)
        sol (layout.chrome-rects {:w w :h h})]
    (if sol.ok
        (do
          (set feasible (+ feasible 1))
          (when (not (layout.no-overlaps? sol.rects))
            (set failures (+ failures 1))
            (print (.. "FAIL overlaps at " w "x" h)))
          (when (not (accumulate [ok true _ r (ipairs sol.rects)]
                       (and ok (layout.rect-in-viewport? r w h))))
            (set failures (+ failures 1))
            (print (.. "FAIL out-of-frame at " w "x" h))))
        (do
          (set infeasible (+ infeasible 1))
          (when (>= w 1024)
            (set failures (+ failures 1))
            (print (.. "FAIL unexpectedly infeasible at " w "x" h)))))))

(print (.. "sweep: " feasible " feasible, " infeasible " infeasible, "
           failures " failures"))
(if (> failures 0) (os.exit 1) (os.exit 0))
