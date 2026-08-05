;; slides/music.fnl — slide II, the catalogue
;; The record deck: four real pressings, or four remastered, on the
;; twelve-column editorial grid. Every card is a cell; nothing is
;; placed twice (R2).

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local molecules (require :untiljapan.molecules))

(local slide-layers
       {:layout "relative w-full h-full overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(local card-delays ["delay-100" "delay-200" "delay-300" "delay-400"])

(fn slide-music [st]
  (let [remix? (store.sub! st :remix?)
        albums (if remix? molecules.remixed-albums molecules.real-albums)]
    (vdom.h :section {:attrs {:data-slide "music"
                              :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive)}}
            [(vdom.h :div {:attrs {:class (atoms.cx "relative z-10 h-full w-full grid grid-cols-12 gap-x-3 md:gap-x-8 pt-28 pb-28 md:pt-36 md:pb-32 "
                                                    atoms.grid.edge)}}
                     [(vdom.h :div {:attrs {:class "col-span-12 flex items-end justify-between border-b border-content/10 pb-6 opacity-0 translate-y-6 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-300"}}
                              [(vdom.h :h2 {:attrs {:class "font-serif text-3xl md:text-5xl tracking-tight uppercase text-content"}}
                                       [(if remix? "Remixed Catalogue" "Record Deck")])
                               (vdom.h :div {:attrs {:class "font-mono text-[9px] tracking-[0.35em] uppercase text-content/50 flex items-center gap-6"}}
                                       [(vdom.h :span {} [(.. (atoms.roman (length albums)) " · UJ")])
                                        (vdom.h :span {:attrs {:class "hidden sm:inline"}} ["Stereo Deck"])])])
                      (vdom.h :div {:attrs {:class "col-span-12 grid grid-cols-2 xl:grid-cols-4 gap-5 md:gap-8 mt-8"}}
                               (icollect [i album (ipairs albums)]
                                 (vdom.h :div {:attrs {:class (atoms.cx "opacity-0 translate-y-8 transition-all duration-[900ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0"
                                                                        (or (. card-delays i) "delay-500"))}}
                                          [(molecules.album-card album)])))])])))

{: slide-layers : slide-music}
