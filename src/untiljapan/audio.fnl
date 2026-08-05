;; audio.fnl — the generative ambient engine, as requests
;;
;; The WebAudio graph is a host concern; this module is the pure
;; mirror the app talks to. app-db only ever mirrors {playing?
;; volume}; the engine state lives behind the host op. The spectrum
;; reducer is pure and testable; the idle mock is deterministic (the
;; host clock, not a wall clock), so the visualizer's silence still
;; has a testable shape.

(local host (require :untiljapan.host))

(local band-count 48)

(local chords
       ;; Am — F — C — G : dreamy indie progression, 4s per chord
       [[110.00 261.63 329.63 659.25]
        [87.31  220.00 261.63 523.25]
        [130.81 196.00 329.63 523.25]
        [98.00  246.94 293.66 587.33]])

(local chord-dur 4.0)

(local engine {:running? false})

(fn running? []
  engine.running?)

(fn start! [volume]
  (set engine.running? true)
  (host.host-call :audio-start volume)
  engine)

(fn stop! []
  (set engine.running? false)
  (host.host-call :audio-stop)
  engine)

(fn set-volume! [v]
  (host.host-call :audio-volume v))

(fn play-switch-sound! []
  (host.host-call :audio-switch))

;; ── spectrum — the signal, reduced to numbers ────────────────────
;; The host returns the raw byte bins; this reducer is the pure
;; banding (mirror of the CLJS original), so the visualizer math is
;; proven headless before a canvas ever exists.
(fn bands-from [data]
  (let [n (length data)
        bands (fcollect [b 1 band-count] 0.0)
        band-fn (fn [b]
                  (let [start (math.floor (* (- b 1) (/ n band-count)))
                        fin (math.floor (* b (/ n band-count)))]
                    (var acc 0.0)
                    (for [i (+ start 1) fin] (set acc (+ acc (. data i))))
                    (tset bands b (/ acc (math.max 1 (- fin start)) 255.0))))
        range (fn [from to step]
                (let [cnt (math.max 1 (math.floor (/ (- to from) step)))
                      finish (math.min n to)]
                  (var acc 0.0)
                  (var i from)
                  (while (< i finish)
                    (set acc (+ acc (. data (+ i 1))))
                    (set i (+ i step)))
                  (/ acc cnt 255.0)))]
    (for [b 1 band-count] (band-fn b))
    {:bands bands
     :bass (range 2 24 2)
     :mid (range 24 128 2)
     :high (range 128 (math.min n 600) 4)
     :level (range 0 (math.min n 512) 2)}))

(fn mock-spectrum! [t]
  ;; deterministic idle signal: the host clock is the timebase (or an
  ;; explicit time in tests), so any frame reproduces exactly
  (let [t (or t (host.host-call :now) 0.0)
        bands (fcollect [i 1 band-count]
                (+ 0.02 (* 0.03 (math.sin (+ t (* (- i 1) 0.15))))))]
    {:bands bands
     :t t
     :bass (+ 0.04 (* 0.02 (math.sin t)))
     :mid (+ 0.03 (* 0.02 (math.sin (* t 1.25))))
     :high (+ 0.01 (* 0.01 (math.sin (* t 1.5))))
     :level (+ 0.03 (* 0.02 (math.sin t)))}))

(fn spectrum! []
  (or (host.host-call :audio-spectrum) (mock-spectrum!)))

{: band-count : chords : chord-dur : running? : start! : stop!
 : set-volume! : play-switch-sound! : bands-from : mock-spectrum!
 : spectrum!}
