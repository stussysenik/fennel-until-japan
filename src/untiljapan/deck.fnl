;; deck.fnl — pure deck logic
;; Deterministic, host-free: the transition state machine, the
;; neighbor index, the single motion primitive, the chrome slot
;; contract. Kept apart from the store so the committee can verify
;; them with unit tests, not anecdotes.

;; R5 — one easing family, framerate-independent:
;;   pos += (target − pos) · (1 − e^(−λ·dt))
(fn settle [from to rate dt]
  (+ from (* (- to from) (- 1.0 (math.exp (* (- rate) dt))))))

(fn index-of-id [slides id]
  (var found nil)
  (each [i s (ipairs slides)]
    (when (= (. s :id) id) (set found (- i 1))))
  found)

(fn neighbor-index [slides active dir]
  ;; 0-based neighbor index, clamped to the deck bounds; an unknown
  ;; active slide resolves to the first neighbor
  (let [idx (or (index-of-id slides active) 0)
        n (length slides)]
    (math.max 0 (math.min (- n 1) (+ idx dir)))))

(fn can-navigate? [current transition-status id]
  (and (not= id current)
       (= transition-status :idle)))

;; ── the fold windows ─────────────────────────────────────────────
;; The machine's two windows, in seconds: the departing spread's
;; fold-out and the arriving spread's fold-in. One source of truth
;; for the events that schedule them and the fold that choreographs
;; them (R5).
(local transition-windows {:out 0.750 :in 0.450})

(fn fold-dir [slides from to]
  ;; the sign of the fold: forward when the target follows the
  ;; active slide, backward otherwise; an unknown slide resolves to
  ;; the first neighbor, exactly as neighbor-index does, so a
  ;; navigation never produces a directionless turn
  (let [fi (or (index-of-id slides from) 0)
        ti (or (index-of-id slides to) 0)]
    (if (> ti fi) 1 -1)))

;; ── chrome slot contract ────────────────────────────────────────
;; The deck's fixed furniture as named 1-based column ranges on the
;; 12-column grid. Slots on the same row must not intersect; the
;; layout solver and the tests both prove it.
(fn slot-overlap? [a b]
  (and (< (. a :start) (. b :end))
       (< (. b :start) (. a :end))))

(fn chrome-collisions [slots]
  (local out [])
  (each [_ a (ipairs slots)]
    (each [_ b (ipairs slots)]
      (when (and (< (tostring (. a :id)) (tostring (. b :id)))
                 (= (. a :row) (. b :row))
                 (slot-overlap? a b))
        (table.insert out [(. a :id) (. b :id)]))))
  out)

(fn valid-chrome? [slots]
  (= 0 (length (chrome-collisions slots))))

;; ── console & hardware definitions ─────────────────────────────
(local console-tags ["UJ-LP-HERO" "UJ-LP-2024" "UJ-TRN-NODE" "UJ-SYS-VOID"])

(fn clamp-volume [v]
  (math.max 0.0 (math.min 1.0 (tonumber v))))

{: settle : neighbor-index : can-navigate?
 : slot-overlap? : chrome-collisions : valid-chrome?
 : console-tags : clamp-volume : index-of-id
 : transition-windows : fold-dir}
