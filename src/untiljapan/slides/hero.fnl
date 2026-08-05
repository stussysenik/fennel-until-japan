;; hero.fnl — slide I, the masthead. Read, never scrolled: backdrop
;; plate below, editorial grid above. Both defined, neither overlaps.

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))

(local slide-layers
       {:layout "relative w-full h-full overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(fn slide-hero [st]
  (let [grade (store.sub! st :color-mode)
        remix? (store.sub! st :remix?)]
    (vdom.h :section {:attrs {:data-slide "hero"
                              :data-cursor "card"
                              :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive)}}
            [(vdom.h :div {:attrs {:class (atoms.cx "absolute inset-0 bg-center bg-cover")
                                   :style (.. "background-image:" "url('https://www.untiljapan.xyz/wp-content/uploads/sites/2789/2025/09/artwork-440x440-1-compressed.jpg');" "filter:" "grayscale(100%) contrast(120%)")}}
                     [])
             (vdom.h :div {:attrs {:class "absolute inset-0 bg-gradient-to-t from-base via-base/30 to-base/60"}} [])
             (vdom.h :div {:attrs {:class (atoms.cx "absolute inset-0 chroma-wash transition-opacity duration-1000"
                                                    (if (= grade :chroma) "opacity-100" "opacity-0"))}}
                     [])
             (vdom.h :div {:attrs {:class (atoms.cx (.. "relative z-10 h-full w-full grid grid-cols-12 gap-x-3 md:gap-x-8 pt-24 pb-20 md:pt-32 md:pb-24 " atoms.grid.edge))}}
                     [(vdom.h :div {:attrs {:class "col-span-12 md:col-span-7 flex flex-col justify-center"}}
                              [(vdom.h :h1 {:attrs {:class "font-serif text-4xl sm:text-5xl md:text-6xl xl:text-7xl tracking-tighter uppercase text-content leading-none opacity-0 translate-y-8 transition-all duration-[1200ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-300"}}
                                       [(if remix? "UntilJapan" "untiljapan")])
                               (vdom.h :div {:attrs {:class "mt-10 h-px w-24 bg-brand opacity-0 scale-x-0 origin-left transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:scale-x-100 delay-700"}}
                                       [])])
                      (vdom.h :div {:attrs {:class "col-span-5 hidden md:flex flex-col items-end justify-center gap-20"}}
                              [(vdom.h :div {:attrs {:class "text-content/30 font-serif text-4xl md:text-6xl [writing-mode:vertical-rl] tracking-[0.4em] select-none opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-500"}}
                                       [(if remix? "静かな旅" "OFFICIAL SITE")])
                               (vdom.h :div {:attrs {:class "text-[9px] font-mono text-content/40 text-right uppercase tracking-[0.2em] leading-relaxed border-t border-content/10 pt-4 opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-1100"}}
                                       [(if remix? "origin: TOKYO EDGE — 東京都 ◉" "distribution: INTERSCOPE · UMG ◉")])])])])))

{: slide-layers : slide-hero}
