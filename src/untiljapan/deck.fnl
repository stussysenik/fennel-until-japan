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
 : console-tags : clamp-volume : index-of-id}
