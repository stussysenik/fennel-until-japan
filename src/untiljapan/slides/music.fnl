;; music.fnl — slide II, the catalog. Four records on the 12-column
;; grid; the system meta reads as a footer rule, not a float.

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local mol (require :untiljapan.molecules))

(local slide-layers
       {:layout "relative w-full h-full overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(fn album-cell [album i]
  (vdom.h :div {:attrs {:class "col-span-12 sm:col-span-6 lg:col-span-3 opacity-0 translate-y-12 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0"
                        :style (.. "transition-delay:" (+ 300 (* i 150)) "ms")}}
          [(mol.album-card album)]))

(fn slide-music [st]
  (let [remix? (store.sub! st :remix?)
        album-list (if remix? mol.remixed-albums mol.real-albums)]
    (vdom.h :section {:attrs {:data-slide "music"
                              :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive)}}
            [(vdom.h :div {:attrs {:class (atoms.cx (.. "relative z-10 w-full h-full flex flex-col justify-center pt-24 pb-20 md:pt-32 md:pb-24 " atoms.grid.edge))}}
                     [(vdom.h :div {:attrs {:class "flex items-end justify-between mb-10 md:mb-14"}}
                              [(vdom.h :h2 {:attrs {:class "font-serif text-4xl md:text-5xl tracking-widest uppercase opacity-0 translate-y-8 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-100"}}
                                       [(if remix? "I / UJ-REMIX" "I / UJ-CATALOG")])
                               (vdom.h :p {:attrs {:class "hidden md:block font-mono text-[9px] tracking-[0.25em] text-content/40 opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-300"}}
                                       [(if remix? "UJ DISC DECK · REMIXED" "UJ DISC DECK · v2·VI")])])
                      (vdom.h :div {:attrs {:class "grid grid-cols-12 gap-x-3 md:gap-x-8 gap-y-10"}}
                              (icollect [i album (ipairs album-list)]
                                (album-cell album (- i 1))))
                      (vdom.h :div {:attrs {:class "mt-10 md:mt-14 border-t border-content/10 pt-4 flex flex-wrap justify-between gap-4 font-mono text-[8px] tracking-[0.25em] text-content/30 uppercase opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-900"}}
                              [(vdom.h :span {} ["UJ DISC DECK · TOKYO ◉"])
                               (vdom.h :span {} ["STEREO · φ"])])])])))

{: slide-layers : slide-music}
