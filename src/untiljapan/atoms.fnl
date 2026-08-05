;; atoms.fnl — the pixel manifest and glyph toolkit
;; The deck is a locked frame: 100vw × 100vh. It is read, never
;; scrolled. One slide per viewport; slides swap through the state
;; machine. Every element occupies a cell of the 12-column editorial
;; grid or a named chrome slot. Nothing is placed twice.
;;
;;   frame (flex row, h-screen w-screen, overflow hidden)
;;   ├── page  (relative flex-1) — the experience
;;   │     layers: atmosphere(0) < content(10) < chrome(50) < transition(100)
;;   │     slots:  nav top · counter bottom-left · hud bottom-right · progress bottom
;;   └── rail  (out of flow when closed; flex sibling when open)
;;
;; Grid: 12 columns · gap-x-8 (2rem) · edge px-12 md:px-20.

(local layer
       {:atmosphere "z-0"
        :content    "z-10"
        :chrome     "z-50"
        :transition "z-100"})

(local grid {:edge "px-12 md:px-20"})

(fn cx [...] 
  (table.concat
   (icollect [_ c (ipairs [...])]
     (when (and c (not= c "") (not= (type c) :boolean)) c))
   " "))

(fn col [n] (.. "col-span-" n))
(fn col-start [n] (.. "col-start-" n))

;; --- Numerals: roman only, or a glyph — never raw digits ---
(local roman-digits
       [[1000 "M"] [900 "CM"] [500 "D"] [400 "CD"] [100 "C"] [90 "XC"]
        [50 "L"] [40 "XL"] [10 "X"] [9 "IX"] [5 "V"] [4 "IV"] [1 "I"]])

(fn roman [n]
  (var out "")
  (var x (math.floor n))
  (each [_ pair (ipairs roman-digits)]
    (let [v (. pair 1) sym (. pair 2)]
      (while (>= x v)
        (set out (.. out sym))
        (set x (- x v)))))
  out)

(fn ticks [lit total]
  (.. (string.rep "▮" (math.floor lit))
      (string.rep "▯" (math.max 0 (- (math.floor total) (math.floor lit))))))

(fn cells [lit total]
  (.. (string.rep "◉" (math.floor lit))
      (string.rep "◯" (math.max 0 (- (math.floor total) (math.floor lit))))))

(fn str-repeat [s n]
  (string.rep s (math.max 0 (math.floor n))))

;; --- Icons (vdom nodes) ---
(fn icon-play []
  {:tag :svg :props {:attrs {:viewBox "0 0 24 24" :class "w-4 h-4 fill-current translate-x-px"}}
   :children [{:tag :path :props {:attrs {:d "M8 5v14l11-7z"}} :children []}]})

(fn icon-pause []
  {:tag :svg :props {:attrs {:viewBox "0 0 24 24" :class "w-4 h-4 fill-current"}}
   :children [{:tag :rect :props {:attrs {:x 6 :y 5 :width 4 :height 14}} :children []}
              {:tag :rect :props {:attrs {:x 14 :y 5 :width 4 :height 14}} :children []}]})

{: layer : grid : cx : col : col-start : roman : ticks : cells : str-repeat
 : icon-play : icon-pause}
