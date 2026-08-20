;; visualizer.fnl — the void, drawn as data
;;
;; The ASCII terminal is computed here as pure data — a cell grid plus
;; colored cells — and handed to the host, which rasterizes it. The
;; tests prove the frame math; the host only prints what it is told.

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local palette (require :untiljapan.palette))
(local audio (require :untiljapan.audio))

(local slide-layers
       {:layout "relative w-full h-screen flex flex-col items-center justify-center overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(local char-h 14)
(local font-string "11px ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace")

;; ── ring geometry (pure) ────────────────────────────────────────
(fn ascii-ring [cx cy radius text-str angle-offset color scale-factor amp char-w]
  (let [r (+ radius (* amp scale-factor))
        num-chars (math.max 6 (math.floor (/ (* 2 math.pi r) (* char-w 1.05))))
        len (length text-str)
        out {}]
    (for [j 0 (- num-chars 1)]
      (let [char-idx (math.fmod j len)
            ch (string.sub text-str (+ char-idx 1) (+ char-idx 1))
            angle (+ angle-offset (* j (/ (* 2 math.pi) num-chars)))
            px (+ cx (* (math.cos angle) r))
            py (+ cy (* (math.sin angle) r))]
        (tset out j {:x (math.floor px) :y (math.floor py) :c ch :fill color})))
    out))

;; ── frame composition (pure) ────────────────────────────────────
(fn header-line [spec cols]
  (let [bass-bars (math.floor (* spec.bass 10))
        bass-str (.. "[" (atoms.str-repeat "=" (math.max 0 (math.min 10 bass-bars)))
                     (atoms.str-repeat " " (math.max 0 (math.min 10 (- 10 bass-bars)))) "]")
        level-cells (atoms.cells (math.max 0 (math.min 3 (math.floor (* spec.level 3.5)))) 3)
        bass-cells (atoms.cells (math.max 0 (math.min 3 (math.floor (* spec.bass 3.5)))) 3)]
    (.. "UNTILJAPAN · TERMINAL — " bass-str " " bass-cells
        " · " level-cells
        " · " (atoms.ticks (math.fmod spec.t 9) 8))))

(fn footer-line [spec]
  (.. "TRANSMISSION ◉ — " (atoms.cells (math.max 0 (math.min 3 (math.floor (* spec.level 3.5)))) 3)))

(fn vinyl-cells [spec cols rows char-w]
  (let [col-split (math.floor (* cols 0.45))
        main-start-row 4
        total-bars (- (- rows 3) main-start-row)
        cx (math.floor (* col-split char-w 0.5))
        cy (math.floor (* (+ main-start-row (/ total-bars 2)) char-h))
        scale-r (math.min 1.0 (/ (* col-split char-w) 480.0))
        spin (* spec.t 0.6)
        out {}]
    (each [_ cell (pairs (ascii-ring cx cy (* 24 scale-r) "UNTILJAPAN • " (* -1.0 spin) :normal (* 4.0 scale-r) spec.level char-w))]
      (tset out (length out) cell))
    (each [_ cell (pairs (ascii-ring cx cy (* 40 scale-r) "- • - • " spin :dim (* 6.0 scale-r) spec.high char-w))]
      (tset out (length out) cell))
    (each [_ cell (pairs (ascii-ring cx cy (* 60 scale-r) "UNTILJAPAN · UJ · MMXXIV · " (* 0.7 spin) :normal (* 8.0 scale-r) spec.mid char-w))]
      (tset out (length out) cell))
    (each [_ cell (pairs (ascii-ring cx cy (* 80 scale-r) "• . • . " (* -0.5 spin) :dim (* 10.0 scale-r) spec.mid char-w))]
      (tset out (length out) cell))
    (each [_ cell (pairs (ascii-ring cx cy (* 100 scale-r) "UNTILJAPAN • UJ-RECORD-DECK • " (* 0.4 spin) :accent (* 12.0 scale-r) spec.bass char-w))]
      (tset out (length out) cell))
    (each [_ cell (pairs (ascii-ring cx cy (* 118 scale-r) "██░░██░░" (* -0.3 spin) :dim (* 15.0 scale-r) spec.bass char-w))]
      (tset out (length out) cell))
    (tset out (length out) {:x cx :y cy :c "O" :fill :accent})
    (let [tremble (* 2.0 spec.bass (math.sin (* spec.t 60.0)))]
      (tset out (length out) {:x (+ cx (* 90 scale-r)) :y (- cy (* 110 scale-r)) :c "O====" :fill :dim})
      (tset out (length out) {:x (+ cx (* 90 scale-r) tremble) :y (- cy (* 96 scale-r)) :c "\\\\" :fill :dim})
      (tset out (length out) {:x (+ cx (* 86 scale-r) tremble) :y (- cy (* 82 scale-r)) :c " \\\\" :fill :dim})
      (tset out (length out) {:x (+ cx (* 82 scale-r) tremble) :y (- cy (* 68 scale-r)) :c "  \\\\" :fill :dim})
      (tset out (length out) {:x (+ cx (* 78 scale-r) tremble) :y (- cy (* 54 scale-r)) :c "   \\\\" :fill :dim})
      (tset out (length out) {:x (+ cx (* 74 scale-r) tremble) :y (- cy (* 40 scale-r)) :c "    \\===*[Stylus]" :fill :accent}))
    out))

(fn bars-cells [spec cols rows char-w]
  (let [col-split (math.floor (* cols 0.45))
        main-start-row 4
        main-end-row (- rows 3)
        total-rows (- main-end-row main-start-row)
        bar-cols (math.min 32 (math.max 16 (math.floor (/ (- cols col-split) 2))))
        gap-cols (if (>= (- cols col-split) 40) 2 1)
        start-x (+ col-split 2)
        out {}]
    (for [i 0 (- bar-cols 1)]
      (let [band-idx (math.fmod (* i 3) 48)
            level (or (. spec.bands (+ band-idx 1)) 0)
            bar-h (math.max 1 (math.floor (* total-rows level)))
            top (- (+ main-start-row total-rows) bar-h)
            color (if (< i 8) :accent (if (< i 24) :accent :normal))
            x (* (+ start-x (* i (+ 1 gap-cols))) char-w)]
        (for [r 0 (- bar-h 1)]
          (tset out (length out) {:x x :y (* (+ top r) char-h) :c "█" :fill color}))))
    out))

(fn frame-data [spec theme cols rows char-w]
  (let [text-color (if (= theme :dark) :paper :ink)
        cells {}]
    (each [_ cell (pairs (vinyl-cells spec cols rows char-w))]
      (tset cells (length cells) cell))
    (each [_ cell (pairs (bars-cells spec cols rows char-w))]
      (tset cells (length cells) cell))
    {:w cols :h rows
     :font font-string
     :char-h char-h
     :trail (if (= theme :dark) "rgba(10, 10, 10, 0.22)" "rgba(250, 250, 250, 0.22)")
     :normal (if (= theme :dark) "rgba(250, 250, 250, 0.8)" "rgba(10, 10, 10, 0.8)")
     :dim (if (= theme :dark) "rgba(250, 250, 250, 0.28)" "rgba(10, 10, 10, 0.28)")
     :accent (.. "rgba(" (palette.accent-rgb) ", 0.95)")
     :rows [(header-line spec cols)
            (atoms.str-repeat "=" cols)
            (atoms.str-repeat "=" cols)
            (atoms.str-repeat "=" cols)]
     :cells cells
     :text-color text-color}))

;; ── the slide ──────────────────────────────────────────────────
(local play-button-layers
       {:layout "w-16 h-16 rounded-full border flex items-center justify-center"
        :aesthetic "border-content/30 text-content"
        :interactive "transition-all duration-500"
        :dynamic ""})

(fn audio-controls [st]
  (let [audio (store.sub! st :audio-state)]
    (vdom.h :div {:attrs {:class "flex items-center gap-8 bg-base/80 backdrop-blur-md px-6 py-3 rounded-full border border-content/10"}}
            [(vdom.h :button {:attrs {:data-cursor "link"
                                      :class (atoms.cx play-button-layers.layout play-button-layers.aesthetic play-button-layers.interactive
                                                       (if audio.playing? "border-brand text-brand" "hover:border-brand hover:text-brand"))}
                              :on {:click [:audio/toggle]}}
                     [(if audio.playing? (atoms.icon-pause) (atoms.icon-play))])
             (vdom.h :div {:attrs {:class "flex items-center gap-3"}}
                     [(vdom.h :span {:attrs {:class "text-[9px] tracking-[0.3em] uppercase text-content/50"}} ["Vol"])
                      (vdom.h :input {:attrs {:type "range" :min 0 :max 1 :step 0.01 :value audio.volume
                                              :class "volume w-28"}
                                      :on {:change [:audio/set-volume]}} [])])
             (vdom.h :div {:attrs {:class "flex items-center gap-2 text-[9px] tracking-[0.3em] uppercase"}}
                     [(vdom.h :span {:attrs {:class (atoms.cx "w-2 h-2 rounded-full bg-brand animate-pulse transition-opacity duration-500"
                                                            (if audio.playing? "opacity-100" "opacity-0"))}}
                              [])
                      (vdom.h :span {:attrs {:class (if audio.playing? "text-brand" "text-content/40")}}
                              [(if audio.playing? "Live — Generative Ambient" "Tap to Listen")])])])))

(fn slide-visualizer [st]
  (let [playing? (store.sub! st :audio-playing?)]
    (vdom.h :section {:attrs {:data-slide "visualizer"
                              :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive "crt-effect crt-flicker")}}
             [(vdom.h :canvas {:attrs {:data-canvas "void"
                                       :class "absolute inset-0 w-full h-full block"}} [])
             (vdom.h :div {:attrs {:class "absolute inset-0 z-10 pointer-events-none flex flex-col items-center justify-center opacity-0 transition-opacity duration-[2000ms] ease-out [.slide-in-view_&]:opacity-100 delay-500"}}
                     [(vdom.h :p {:attrs {:class (atoms.cx "font-serif text-4xl md:text-6xl text-content/95 tracking-widest text-center px-6 transition-all duration-700"
                                                           (if playing? "opacity-20 scale-95" "opacity-100 scale-100 animate-pulse-soft"))}}
                              ["The Void"])
                      (vdom.h :p {:attrs {:class "mt-6 text-[10px] tracking-[0.5em] uppercase text-content/50 font-sans"}}
                              ["The Deck"])
                      (vdom.h :div {:attrs {:class "mt-12 pointer-events-auto opacity-0 translate-y-6 transition-all duration-[1200ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-900"}}
                               [(audio-controls st)])])
             (vdom.h :div {:attrs {:class "absolute top-24 right-8 md:right-12 z-20 text-[9px] tracking-[0.4em] uppercase text-content/40 [writing-mode:vertical-rl] select-none opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-[1200ms]"}}
                     ["虚空 — The Void"])])))

{: slide-layers : ascii-ring : frame-data : audio-controls : slide-visualizer}
