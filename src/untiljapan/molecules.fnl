;; molecules.fnl — the chrome, the catalog, the rail
;;
;; Pure vdom builders: given the store they return the tree. The
;; four-layer matrix (layout / aesthetic / interactive / dynamic)
;; keeps purpose explicit; the host renders nothing the tests haven't
;; seen. Event intents ride in :on — vectors [:event id arg...] or
;; bare ids (the host supplies input values for :change/:input).

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))

;; ── navigation ──────────────────────────────────────────────────
(local nav-layers
       {:layout (.. "absolute top-0 inset-x-0 flex justify-between items-center px-12 md:px-20 py-8 select-none "
                    atoms.layer.chrome)
        :aesthetic "mix-blend-difference text-white font-serif tracking-[0.35em] uppercase"
        :interactive ""})

(local nav-links
       [{:id :music :label "I / LP"}
        {:id :newsletter :label "II / TRN"}
        {:id :visualizer :label "III / SYS"}])

(fn nav-bar [st]
  (let [active (store.sub! st :active-slide)
        index (store.sub! st :active-slide-index)
        theme (store.sub! st :theme)
        link-el (fn [link]
                  (vdom.h :a {:attrs {:data-cursor "link"
                                      :class (atoms.cx "relative text-[10px] font-sans tracking-[0.3em] uppercase font-light cursor-pointer transition-colors duration-300 hover:text-brand")
                                      :href "#"}
                              :on {:click [:carousel/go-to {:id link.id :at (. st :clock)}]}}
                          [link.label
                           (vdom.h :span {:attrs {:class (atoms.cx "absolute -bottom-2 left-0 h-px bg-brand transition-all duration-500"
                                                                  (if (= link.id active) "w-full opacity-100" "w-0 opacity-0"))}}
                                   [])]))
        count-el (vdom.h :span {:attrs {:class "hidden sm:inline text-[10px] text-content/50 tabular-nums ml-2 font-sans"}}
                         [(.. (atoms.roman (+ index 1)) " / " (atoms.roman 4))])
        theme-el (vdom.h :button {:attrs {:data-cursor "link"
                                          :class "ml-4 md:ml-8 text-[9px] tracking-[0.3em] uppercase hover:text-brand transition-colors duration-300"}
                                  :on {:click [:theme/toggle]}}
                         [(if (= theme :dark) "Light" "Dark")])]
    (vdom.h :nav {:attrs {:class (atoms.cx nav-layers.layout nav-layers.aesthetic nav-layers.interactive)}}
            [(vdom.h :div {:attrs {:data-cursor "link"
                                   :class "text-xl cursor-pointer hover:text-brand transition-colors duration-300"}
                           :on {:click [:carousel/go-to {:id :hero :at (. st :clock)}]}}
                     ["UntilJapan"])
             (let [children (let [out []]
                              (each [_ link (ipairs nav-links)]
                                (table.insert out (link-el link)))
                              (table.insert out count-el)
                              (table.insert out theme-el)
                              out)]
               (vdom.h :div {:attrs {:class "hidden sm:flex gap-8 md:gap-12 items-center"}}
                       children))])))

;; ── progress & counter ──────────────────────────────────────────
(fn progress-bar [st]
  (let [index (store.sub! st :active-slide-index)
        count (store.sub! st :slide-count)
        pct (math.floor (* (/ (+ index 1) count) 100))]
    (vdom.h :div {:attrs {:class (.. "absolute top-0 inset-x-0 h-px bg-content/15 " atoms.layer.chrome)}}
            [(vdom.h :div {:attrs {:class "h-px bg-brand progress-fill"
                                   :style (.. "--progress:" pct "%")}}
                     [])])))

(fn slide-counter [st]
  (let [index (store.sub! st :active-slide-index)
        count (store.sub! st :slide-count)]
    (vdom.h :div {:attrs {:class (atoms.cx "absolute bottom-12 left-12 md:bottom-16 md:left-20 flex items-end gap-3 font-serif mix-blend-difference text-white select-none"
                                          atoms.layer.chrome)}}
            [(vdom.h :span {:attrs {:class "text-2xl"}} [(atoms.roman (+ index 1))])
             (vdom.h :span {:attrs {:class "text-sm text-white/40 mb-1"}} [(.. "/ " (atoms.roman count))])])))

;; ── the catalog ─────────────────────────────────────────────────
(local real-albums
       [{:id :dogfood :title "dogfood" :year "MMXXV" :tracks 12 :featured? true :cat "UJ-LP-2025" :tint "from-brand/20 via-base to-base"}
        {:id :child-soldier :title "Child Soldier" :year "MMXXV" :tracks 11 :featured? false :cat "UJ-LP-2025-CS" :tint "from-base via-base to-base"}
        {:id :born-under-punches :title "BornUnderPunches" :year "MMXXIV" :tracks 8 :featured? false :cat "UJ-EP-2024" :tint "from-base via-brand/5 to-base"}
        {:id :trompe-loeil :title "trompe l'oeil" :year "MMXXIII" :tracks 14 :featured? false :cat "UJ-LP-2023" :tint "from-base via-base to-base"}])

(local remixed-albums
       [{:id :safe-travels :title "Safe Travels" :year "MMXXIV" :tracks 8 :featured? true :cat "UJ-LP-2024" :tint "from-brand/20 via-base to-base"}
        {:id :knowing :title "Knowing" :year "MMXXIII" :tracks 7 :featured? false :cat "UJ-EP-2023" :tint "from-base via-base to-base"}
        {:id :until-then :title "Until Then" :year "MMXXII" :tracks 9 :featured? false :cat "UJ-LP-2022" :tint "from-base via-brand/5 to-base"}
        {:id :dark-days :title "Dark Days" :year "MMXXI" :tracks 6 :featured? false :cat "UJ-LP-2021" :tint "from-base via-base to-base"}])

(local barcode-widths [1 2 1 3 1 2 4 1 2 1 3 1])

(fn album-card [album]
  (let [vinyl-class "absolute top-4 bottom-4 right-0 w-[92%] aspect-square rounded-full bg-[#121212] z-0 transition-all duration-700 cubic-bezier(0.16, 1, 0.3, 1) group-hover:translate-x-[45%] group-hover:rotate-180 flex items-center justify-center shadow-xl"
        label-circle (vdom.h :div {:attrs {:class "w-[30%] h-[30%] rounded-full bg-brand/85 flex items-center justify-center border border-[#161616] select-none"}}
                             [(vdom.h :div {:attrs {:class "w-2.5 h-2.5 rounded-full bg-base"}} [])])
        vinyl (vdom.h :div {:attrs {:class vinyl-class
                                    :style (.. "background:" "repeating-radial-gradient(circle, #242424, #242424 1px, #101010 2px, #101010 4px)")}}
                      [label-circle])
        header (vdom.h :div {:attrs {:class "flex justify-between items-start font-mono text-[9px] tracking-[0.25em] text-content/40 uppercase"}}
                       [(vdom.h :span {} [album.year])
                        (vdom.h :span {} [album.cat])])
        title-block (vdom.h :div {:attrs {:class "my-auto"}}
                            [(vdom.h :h3 {:attrs {:class "font-serif text-2xl md:text-3xl font-bold tracking-wide uppercase leading-tight text-content"}}
                                     [album.title])
                             (vdom.h :p {:attrs {:class "mt-1.5 font-mono text-[8px] tracking-[0.3em] text-brand/80 uppercase font-light"}}
                                     [(.. (atoms.roman album.tracks) " · UJ RECORD DECK · STEREO")])])
        barcode (vdom.h :div {:attrs {:class "flex gap-[1.5px] h-6 items-end opacity-35 group-hover:opacity-75 transition-opacity duration-500"}}
                        (icollect [_ w (ipairs barcode-widths)]
                          (vdom.h :div {:attrs {:class "bg-content"
                                                :style (.. "width:" w "px" ";" "height:100%")}}
                                  [])))
        footer (vdom.h :div {:attrs {:class "flex justify-between items-end"}}
                       [(vdom.h :span {:attrs {:class "font-mono text-[9px] tracking-[0.3em] text-content/60 group-hover:text-brand transition-colors duration-300 uppercase"}}
                                ["Listen ↗"])
                        barcode])
        face (vdom.h :div {:attrs {:class "relative z-10 w-full h-full bg-base text-content border border-content/12 flex flex-col justify-between p-6 shadow-md transition-all duration-500 group-hover:shadow-xl group-hover:-translate-y-1"}}
                     [header title-block footer])]
    (vdom.h :a {:attrs {:data-cursor "card"
                        :class "relative group w-full aspect-square flex items-center select-none block"
                        :href "#"}}
            [vinyl face])))

;; ── the transmission form ───────────────────────────────────────
(fn newsletter-form [st]
  (let [newsletter (store.sub! st :newsletter)
        success (vdom.h :div {:attrs {:class "text-center"}}
                        [(vdom.h :p {:attrs {:class "font-serif text-3xl md:text-4xl text-content"}}
                                 ["ようこそ // CONNECTED"])
                         (vdom.h :button {:attrs {:class "mx-auto text-content/50 hover:text-brand mt-4 font-bold text-sm tracking-[0.3em] uppercase"}
                                          :on {:click [:newsletter/reset]}}
                                  ["AGAIN"])])
        email (vdom.h :input {:attrs {:type "email" :name "email" :required true
                                      :placeholder "EMAIL..."
                                      :value newsletter.email
                                      :class (atoms.cx "w-full py-4 pr-4 bg-transparent outline-none text-2xl text-content font-serif italic"
                                                        (if (= newsletter.status :loading) "opacity-40 pointer-events-none" ""))}
                             :on {:change :newsletter/email-changed}} [])
        enter (vdom.h :button {:attrs {:type "submit"
                                       :data-cursor "link"
                                       :class (atoms.cx "flex items-center gap-3 px-2 py-4 font-bold text-sm tracking-[0.3em] uppercase text-content hover:text-brand transition-colors duration-300"
                                                         (if (= newsletter.status :loading) "text-content/40 pointer-events-none" ""))}}
                        [(if (= newsletter.status :loading)
                             (vdom.h :span {:attrs {:class "w-4 h-4 border border-content/30 border-t-content rounded-full animate-spin"}} [])
                             "ENTER")])
        form (vdom.h :form {:attrs {:class (atoms.cx "relative flex items-center w-full border-b border-content/20 focus-within:border-brand transition-colors duration-500")}
                            :on {:submit [:newsletter/submit]}}
                     [email enter])]
    (if (= newsletter.status :success) success form)))

;; ── the review rail — outside the experience ────────────────────
(local rail-chrome
       {:frame "bg-[#1e1e1e] text-[#cccccc] font-mono border-l border-[#3a3a3a]"
        :dim "text-[#777777]"
        :faint "text-[#555555]"})

(fn panel-toggle [label key val]
  (vdom.h :div {:attrs {:class "flex items-center justify-between gap-3 px-3 py-1.5 cursor-pointer hover:bg-[#2a2a2a]"}
                :on {:click [:pitch-panel/toggle key]}}
          [(vdom.h :span {:attrs {:class (atoms.cx "text-[9px] uppercase tracking-[0.25em]" rail-chrome.dim)}} [label])
           (vdom.h :span {:attrs {:class (atoms.cx "text-[11px]" (if val "text-brand" rail-chrome.faint))}}
                   [(if val "◆" "◇")])]))

(fn rail-section [title children]
  (vdom.h :div {:attrs {:class "px-1"}}
          [(vdom.h :div {:attrs {:class (atoms.cx "px-2 pt-3 pb-1 text-[8px] uppercase tracking-[0.35em]" rail-chrome.faint)}}
                   [title])
           (table.unpack children)]))

(fn rail-body [st]
  (let [panel (store.sub! st :pitch-panel)
        grade (store.sub! st :color-mode)
        remix? (store.sub! st :remix?)]
    (vdom.h :div {:attrs {:class "absolute inset-0 flex flex-col"}}
            [(vdom.h :div {:attrs {:class "flex items-center justify-between px-3 h-10 border-b border-[#3a3a3a] bg-[#2a2a2a] shrink-0"}
                           :on {:click [:pitch-panel/toggle :visible?]}}
                     [(vdom.h :span {:attrs {:class "text-[9px] uppercase tracking-[0.35em] text-[#bbbbbb] cursor-pointer"}} ["Review"])
                      (vdom.h :span {:attrs {:class (atoms.cx "text-[10px] cursor-pointer" rail-chrome.faint)}} ["–"])])
             (vdom.h :div {:attrs {:class "flex-1 overflow-y-auto pb-4"}}
                     [(rail-section "GLOBAL"
                                    [(panel-toggle "Motion" :animations? panel.animations?)
                                     (panel-toggle "Grid" :grid-lines? panel.grid-lines?)
                                     (vdom.h :div {:attrs {:class "flex items-center justify-between gap-3 px-3 py-1.5 cursor-pointer hover:bg-[#2a2a2a]"}
                                                   :on {:click [:remix/toggle]}}
                                             [(vdom.h :span {:attrs {:class (atoms.cx "text-[9px] uppercase tracking-[0.25em]" rail-chrome.dim)}} ["Remaster"])
                                              (vdom.h :span {:attrs {:class (atoms.cx "text-[11px]" (if remix? "text-brand" rail-chrome.faint))}}
                                                      [(if remix? "◆" "◇")])])])
                      (rail-section "GRADE"
                                    [(vdom.h :div {:attrs {:class "flex items-center justify-between gap-3 px-3 py-1.5 cursor-pointer hover:bg-[#2a2a2a]"}
                                                   :on {:click [:color-mode/toggle]}}
                                             [(vdom.h :span {:attrs {:class (atoms.cx "text-[9px] uppercase tracking-[0.25em]" rail-chrome.dim)}} ["Grade"])
                                              (vdom.h :span {:attrs {:class (atoms.cx "text-[11px] tracking-[0.2em]" (if (= grade :chroma) "text-brand" rail-chrome.faint))}}
                                                      [(if (= grade :chroma) "CHROMA" "MONO")])])])
                      (rail-section "SLIDES"
                                    [(panel-toggle "I · Hero" :hero? panel.hero?)
                                     (panel-toggle "II · Catalog" :music? panel.music?)
                                     (panel-toggle "III · Transmission" :newsletter? panel.newsletter?)
                                     (panel-toggle "IV · The Void" :visualizer? panel.visualizer?)])
                      (rail-section "NODES"
                                    [(vdom.h :div {:attrs {:class "px-3 py-1 space-y-1"}}
                                             [(vdom.h :div {:attrs {:class "text-brand/90 text-[9px] tracking-[0.15em]"}} ["I · HAXE — VALORIC"])
                                              (vdom.h :div {:attrs {:class "text-brand/90 text-[9px] tracking-[0.15em]"}} ["II · TYPESCRIPT — TAURI"])
                                              (vdom.h :div {:attrs {:class "text-brand/90 text-[9px] tracking-[0.15em]"}} ["III · CLJS — UNTILJAPAN"])
                                              (vdom.h :div {:attrs {:class "text-[#bb99ff] font-bold text-[9px] tracking-[0.15em]"}} ["IV · FENNEL — THIS DECK"])])])
                      (vdom.h :div {:attrs {:class (atoms.cx "mt-4 px-3 text-[8px] uppercase tracking-[0.35em]" rail-chrome.faint)}}
                              ["UNTILJAPAN · REVIEW DECK vII"])])])))

(fn review-panel [st]
  (let [panel (store.sub! st :pitch-panel)]
    (if panel.visible?
        (vdom.h :div {:attrs {:class (atoms.cx "relative h-screen w-72 shrink-0 overflow-hidden select-none" rail-chrome.frame)}}
                [(rail-body st)])
        (vdom.h :div {:attrs {:class "fixed right-0 top-1/2 -translate-y-1/2 z-[9999] group"}
                      :on {:click [:pitch-panel/toggle :visible?]}}
                [(vdom.h :div {:attrs {:class (atoms.cx "flex items-center gap-2 bg-[#1e1e1e] border border-[#3a3a3a] border-r-0 py-4 pl-2 pr-1.5 cursor-pointer hover:bg-[#2a2a2a] transition-colors duration-300")
                                       :data-cursor "link"}}
                         [(vdom.h :span {:attrs {:class "w-1 h-1 rounded-full bg-brand"}} [])
                          (vdom.h :span {:attrs {:class (atoms.cx "text-[8px] uppercase tracking-[0.4em] [writing-mode:vertical-rl] rotate-180" rail-chrome.dim "group-hover:text-[#bbbbbb] transition-colors duration-300")}}
                                  ["Review"])])]))))

{: nav-layers : nav-links : nav-bar : progress-bar : slide-counter
 : real-albums : remixed-albums : album-card : newsletter-form
 : review-panel}
