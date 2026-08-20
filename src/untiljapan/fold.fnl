;; fold.fnl — the arrival choreography, as data
;;
;; The seam between spreads: from the moment navigation commits
;; until the machine rests, every frame derives a pose for the
;; departing and arriving slides from the store clock alone — no
;; timers, no CSS transitions, no browser. The departing page folds
;; away over a crease; the arriving page waits edge-on at the same
;; crease, then unfolds into place. Forward, the crease is the
;; right edge; backward, the left.
;;
;; Motion is one system (R5): progress is the settle primitive, so
;; two frames of dt equal one frame of 2dt exactly as they do for
;; the cursor. The pose is a style string the wrapper samples each
;; frame; at rest the fold returns nothing and the class-driven
;; entrances take over untouched. Deterministic pixels: same clock,
;; same frame, forever.

(local deck (require :untiljapan.deck))

(local fold-angle 84.0)
(local peek-opacity 0.05)
(local lam-out 6.0)
(local lam-in 10.0)
(local perspective 1600)

(local axes
       {1 {:origin "right center" :out -1.0 :in 1.0}
        -1 {:origin "left center" :out 1.0 :in -1.0}})

(fn t-of [elapsed lam]
  (deck.settle 0.0 1.0 lam (math.max 0.0 elapsed)))

(fn fold-style [origin rot opacity]
  (.. "transform: perspective(" perspective "px) rotateY("
      (string.format "%.1f" rot) "deg); opacity: " (string.format "%.2f" opacity)
      "; transform-origin: " origin
      "; backface-visibility: hidden; will-change: transform, opacity"))

(fn pose-for [transition slide clock]
  ;; the pose of `slide` at `clock`: {:style .. :angle .. :opacity ..}
  ;; or nil when the fold doesn't touch it. Pure: same inputs, same
  ;; frame, forever. A navigation committed without a clock stamp
  ;; (tests, or a bare-id dispatch) folds nothing — the class flip
  ;; carries, exactly as before.
  (let [status (. transition :status)
        from (. transition :from)
        to (. transition :to)
        dir (or (. transition :dir) 1)
        started (. transition :started-at)
        axis (. axes dir)
        elapsed (and started (- clock started))]
    (if (or (not elapsed) (< elapsed 0.0))
        nil
        (if (= status :switching)
            (if (= slide from)
                (let [t (t-of elapsed lam-out)]
                  {:style (fold-style axis.origin (* axis.out fold-angle t)
                                      (- 1.0 (* 0.94 t)))
                   :angle (* axis.out fold-angle t)
                   :opacity (- 1.0 (* 0.94 t))})
                (if (= slide to)
                    {:style (fold-style axis.origin (* axis.in fold-angle)
                                        peek-opacity)
                     :angle (* axis.in fold-angle)
                     :opacity peek-opacity}
                    nil))
            (if (and (= status :resolving) (= slide to))
                (let [t (t-of (- elapsed deck.transition-windows.out) lam-in)]
                  {:style (fold-style axis.origin
                                      (* axis.in fold-angle (- 1.0 t)) t)
                   :angle (* axis.in fold-angle (- 1.0 t))
                   :opacity t})
                nil)))))

(fn poses [transition clock]
  ;; every posed slide this frame, as [{:slide .. :style ..}]
  (local out [])
  (let [from (. transition :from)
        to (. transition :to)
        pf (and from (pose-for transition from clock))
        pt (and to (pose-for transition to clock))]
    (when pf (table.insert out {:slide from :style pf.style}))
    (when pt (table.insert out {:slide to :style pt.style}))
    out))

{: pose-for : poses : t-of : fold-angle : peek-opacity : lam-out : lam-in}
