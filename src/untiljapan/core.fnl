;; core.fnl — the composition root
;;
;; One pure function of the store. The host renders it, the tests
;; prove it. Event wiring (keys, wheel, pointer) is host work: the
;; host dispatches into the store; this file only declares the tree.

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local deck (require :untiljapan.deck))
(local mol (require :untiljapan.molecules))
(local cursor (require :untiljapan.cursor))
(local texture (require :untiljapan.texture))
(local hero (require :untiljapan.slides.hero))
(local music (require :untiljapan.slides.music))
(local newsletter (require :untiljapan.slides.newsletter))
(local visualizer (require :untiljapan.slides.visualizer))
(local audio (require :untiljapan.audio))

;; ── transition overlay ──────────────────────────────────────────
(fn compiler-switch-overlay []
  (vdom.h :div {:attrs {:class "absolute inset-0 z-[100] bg-base flex flex-col items-center justify-center gap-8 crt-effect"}}
          [(vdom.h :div {:attrs {:class "w-48 h-px bg-content/20 relative overflow-hidden"}}
                   [(vdom.h :div {:attrs {:class "h-full bg-brand progress-fill"}}
                            [])])
           (vdom.h :div {:attrs {:class "font-mono text-[9px] tracking-[0.3em] text-content/35"}}
                   ["UNTILJAPAN · v2·VI · CXLII LOC"])]))

;; ── bottom chrome slot: arrows, REC, volume, levels ─────────────
(fn bottom-console [st]
  (let [index (store.sub! st :active-slide-index)
        count (store.sub! st :slide-count)
        audio (store.sub! st :audio-state)
        remix? (store.sub! st :remix?)
        prev-btn (vdom.h :button {:attrs {:class "w-8 h-8 rounded hw-button text-[10px] text-content"
                                          :disabled (= index 0)
                                          :data-cursor "link"
                                          :aria-label "previous"}
                                  :on {:click [:carousel/prev]}}
                         ["◄◄"])
        play-btn (vdom.h :button {:attrs {:class (atoms.cx "w-10 h-8 rounded hw-button text-xs"
                                                           (if audio.playing? "hw-button-active" ""))
                                          :data-cursor "link"
                                          :aria-label "toggle audio"}
                                  :on {:click [:audio/toggle]}}
                         [(if audio.playing? "⏸" "▶")])
        next-btn (vdom.h :button {:attrs {:class "w-8 h-8 rounded hw-button text-[10px] text-content"
                                          :disabled (= index (- count 1))
                                          :data-cursor "link"
                                          :aria-label "next"}
                                  :on {:click [:carousel/next]}}
                         ["►►"])
        remix-btn (vdom.h :button {:attrs {:class (atoms.cx "w-10 h-8 rounded hw-button text-[8px] font-mono tracking-widest font-bold"
                                                            (if remix? "hw-button-active" ""))
                                          :data-cursor "link"
                                          :aria-label "toggle remix mode"}
                                   :on {:click [:remix/toggle]}}
                          ["RMX"])
        console-tag (or (. deck.console-tags (+ index 1)) "UJ-SYS-DECK")]
    (vdom.h :div {:attrs {:class (atoms.cx "absolute bottom-0 inset-x-0 h-16 md:h-20 hw-console flex items-center justify-between px-6 md:px-12 z-50 select-none"
                                          atoms.layer.chrome)}}
            [(mol.progress-bar st)
             (vdom.h :div {:attrs {:class "flex items-center gap-3.5"}}
                     [(vdom.h :div {:attrs {:class "flex items-end gap-1 font-serif text-content leading-none"}}
                              [(vdom.h :span {:attrs {:class "text-2xl font-semibold"}} [(atoms.roman (+ index 1))])
                               (vdom.h :span {:attrs {:class "text-[10px] text-content/40 mb-0.5"}} [(.. "/ " (atoms.roman count))])])
                      (vdom.h :span {:attrs {:class "hidden sm:inline w-px h-3 bg-content/15"}} [])
                      (vdom.h :span {:attrs {:class "hidden sm:inline font-mono text-[9px] tracking-[0.25em] text-content/30 uppercase"}}
                              [console-tag])])
             (vdom.h :div {:attrs {:class "flex items-center gap-2"}}
                     [prev-btn play-btn next-btn remix-btn])
             (vdom.h :div {:attrs {:class "flex items-center gap-4 font-mono text-[9px] tracking-[0.2em] text-content/40"}}
                     [(vdom.h :span {:attrs {:class "flex items-center gap-1.5"}}
                              [(vdom.h :span {:attrs {:class (atoms.cx "w-1.5 h-1.5 rounded-full transition-all duration-300"
                                                                        (if audio.playing? "bg-brand animate-pulse" "bg-content/20"))}}
                                       [])
                               "REC"])
                      (vdom.h :span {:attrs {:class "w-px h-3 bg-content/15"}} [])
                      (vdom.h :div {:attrs {:class "hidden md:flex items-center gap-2"}}
                              [(vdom.h :span {} ["VOL"])
                               (vdom.h :input {:attrs {:class "volume w-16 pointer-events-auto"
                                                       :type "range" :min 0 :max 1 :step 0.05 :value audio.volume}
                                               :on {:change [:audio/set-volume]}} [])])
                      (vdom.h :span {:attrs {:class "hidden md:inline w-px h-3 bg-content/15"}} [])
                      (vdom.h :span {:attrs {:class "tabular-nums text-content/30"}}
                              [(atoms.ticks (math.fmod (math.floor (/ (os.time) 1)) 9) 8)])])])))

;; ── the carousel ────────────────────────────────────────────────
(fn carousel [st]
  (let [active (store.sub! st :active-slide)
        transition (store.sub! st :transition)
        panel (store.sub! st :pitch-panel)
        resolving? (= transition.status :resolving)
        current (if (= transition.status :switching) transition.from active)
        slide-el (if (= current :hero) (if panel.hero? (hero.slide-hero st) nil)
                   (= current :music) (if panel.music? (music.slide-music st) nil)
                   (= current :newsletter) (if panel.newsletter? (newsletter.slide-newsletter st) nil)
                   (= current :visualizer) (if panel.visualizer? (visualizer.slide-visualizer st) nil)
                   nil)]
    (vdom.h :div {:attrs {:id "carousel"
                          :class (atoms.cx "relative w-full h-full overflow-hidden bg-base" atoms.layer.content)}}
            [(vdom.h :div {:attrs {:class (atoms.cx "w-full h-full slide-in-view deck-follow"
                                                    (if resolving? "slide-active-enter slide-active-enter-done" "")
                                                    (if (= transition.status :switching) "glitching-active" ""))}}
                     [slide-el])
             (if (= transition.status :switching) (compiler-switch-overlay) nil)])))

(fn precision-grid [st]
  (let [panel (store.sub! st :pitch-panel)]
    (if panel.grid-lines?
        (vdom.h :div {:attrs {:class (atoms.cx "absolute inset-0 pointer-events-none precision-grid" atoms.layer.atmosphere)}}
                [])
        nil)))

;; ── the page: atmosphere < content < chrome < transition ────────
(fn app [st]
  (let [panel (store.sub! st :pitch-panel)]
    (vdom.h :div {:attrs {:class (atoms.cx "relative flex h-screen w-screen overflow-hidden bg-base select-none"
                                           (if panel.animations?
                                               ""
                                               "[*]:!transition-none [*]:!duration-0 [*]:!animate-none"))}}
            [(vdom.h :div {:attrs {:class "relative flex-1 h-screen overflow-hidden crt-effect"}}
                     [(vdom.h :div {:attrs {:class "analog-noise"}} [])
                      (vdom.h :div {:attrs {:class "vhs-tracking-bar"}} [])
                      (texture.texture-layer)
                      (precision-grid st)
                      (bottom-console st)
                      (mol.nav-bar st)
                      (carousel st)])
             (mol.review-panel st)
             (cursor.cursor-layer)])))

{: compiler-switch-overlay : bottom-console : carousel : precision-grid : app}
