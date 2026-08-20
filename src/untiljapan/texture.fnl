;; texture.fnl — the painted grain, as pure data
;;
;; Early-assembly stance: the texture is a buffer we own, not a CSS
;; filter. 256 × 144 logical pixels (the classic VGA pitch), scaled
;; by the compositor with pixelated sampling. Three explicit passes:
;;
;;   pass I  · scanlines — every third row lifted toward black
;;   pass II · vignette  — radial falloff weight, computed once
;;   pass III· grain     — seeded LCG noise, repainted per frame
;;
;; Deterministic: the LCG is seeded once per session, so any frame
;; can be reproduced from the seed alone. The pixel math is pure —
;; tests assert the shapes; the host blits the buffer.

(local host (require :untiljapan.host))
(local vdom (require :untiljapan.vdom))

(local w 256)
(local h 144)

(fn lcg-next [state]
  (% (+ (* state 1664525) 1013904223) 4294967296))

;; pass II — vignette weights, computed once: radial falloff in
;; [0.3, 1.0] so the frame reads as a worn lens.
(fn vignette []
  (fcollect [y 0 (- h 1)]
    (fcollect [x 0 (- w 1)]
      (let [nx (- (/ x w) 0.5)
            ny (- (/ y h) 0.5)
            dist (math.sqrt (+ (* nx nx) (* ny ny)))]
        (math.min 1.0 (+ 0.3 (* dist 1.25)))))))

;; pass III — one seeded frame: rgba planes as flat arrays.
;; Scanlines (row % 3 == 2) are dark bands; the rest are white grain
;; weighted by the vignette. Everything deterministic from the seed.
(fn frame-pixels [seed]
  (let [vig (vignette)
        size (* w h)
        px (fcollect [i 0 (- (* size 4) 1)] 0)
        lcg {:v seed}
        next (fn []
               (set lcg.v (lcg-next lcg.v))
               (% lcg.v 256))]
    (for [i 0 (- size 1)]
      (let [a (* 4 i)
            row-y (% (math.floor (/ i w)) 3)
            v (. (. vig (+ (math.floor (/ i w)) 1)) (+ (% i w) 1))
            grain (+ 3 (next))]
        (if (= row-y 2)
            (do (tset px a 0) (tset px (+ a 1) 0) (tset px (+ a 2) 0)
                (tset px (+ a 3) (math.floor (* 38 v))))
            (do (tset px a 255) (tset px (+ a 1) 255) (tset px (+ a 2) 255)
                (tset px (+ a 3) (math.min 255 (math.floor (* grain v))))))))
    px))

(fn paint! [seed]
  (host.host-call :canvas-texture (frame-pixels seed)))

(fn texture-layer []
  (vdom.h :canvas {:attrs {:data-canvas "texture"
                           :class "absolute inset-0 w-full h-full pointer-events-none z-0 opacity-30 bg-transparent"}}
          []))

{: w : h : lcg-next : vignette : frame-pixels : paint! : texture-layer}
