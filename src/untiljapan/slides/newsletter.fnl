;; newsletter.fnl — slide III, the transmission. Editorial split:
;; plate left (5 cols), form right (6 cols, offset). No floats, no
;; blobs, no overlap.

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local mol (require :untiljapan.molecules))

(local slide-layers
       {:layout "relative w-full h-full overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(local social-links
       [{:label "Instagram" :href "https://www.instagram.com/untiljapan/"}
        {:label "X.com" :href "https://x.com/fujidreams"}
        {:label "Soundcloud" :href "https://soundcloud.com/untiljapan"}
        {:label "Discord" :href "https://discord.com/invite/PunBNcaRq7"}])

(fn slide-newsletter [st]
  (let [remix? (store.sub! st :remix?)
        plate (vdom.h :div {:attrs {:class "relative border border-content/12 bg-base p-2 shadow-2xl group overflow-hidden w-full max-w-md"}}
                      [(vdom.h :div {:attrs {:class "absolute inset-0 bg-brand/10 opacity-0 group-hover:opacity-100 transition-opacity duration-500 pointer-events-none z-10"}} [])
                       (vdom.h :img {:attrs {:src "/starting-soon.png"
                                             :alt "About to Start"
                                             :class "w-full aspect-[2/1] object-cover filter grayscale contrast-125 saturate-0 transition-transform duration-700 group-hover:scale-[1.03]"}} [])
                       (vdom.h :div {:attrs {:class "mt-2 flex justify-between font-mono text-[8px] tracking-[0.2em] text-content/40 uppercase px-1"}}
                               [(vdom.h :span {} ["DECAY MODEL · STARTING SOON"])
                                (vdom.h :span {} ["TASTE-◉"])])])
        plate-col (vdom.h :div {:attrs {:class "col-span-12 md:col-span-5 flex justify-center opacity-0 -translate-x-12 transition-all duration-[1200ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-200"}}
                          [plate])
        social-row (vdom.h :div {:attrs {:class "flex flex-wrap gap-4 text-[10px] font-mono tracking-[0.15em]"}}
                          (icollect [_ link (ipairs social-links)]
                            (vdom.h :a {:attrs {:href link.href :target "_blank"
                                                :class "text-content/60 hover:text-brand transition-colors duration-300"}}
                                    [link.label])))
        remix-block (vdom.h :div {:attrs {:class "text-[9px] font-mono text-content/35 max-w-xs mx-auto md:mx-0 mt-12 leading-relaxed border-t border-content/10 pt-6 uppercase tracking-[0.15em] text-left"}}
                            ["TOKYO ◉ — 35.6812° N · 139.7671° E"])
        links-block (vdom.h :div {:attrs {:class "mt-12 border-t border-content/10 pt-6 text-left"}}
                          [(vdom.h :div {:attrs {:class "text-[9px] font-mono text-content/35 uppercase tracking-[0.15em] mb-3.5"}}
                                   ["connect / social"])
                           social-row])
        right-col (vdom.h :div {:attrs {:class "col-span-12 md:col-span-6 md:col-start-7 text-center md:text-left flex flex-col justify-center"}}
                        [(vdom.h :h2 {:attrs {:class "font-serif text-2xl sm:text-4xl md:text-5xl mb-8 tracking-widest uppercase text-content opacity-0 translate-y-8 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-300"}}
                                 [(if remix? "II / UJ-TRANSMISSION" "II / UJ-NEWSLETTER")])
                         (vdom.h :div {:attrs {:class "opacity-0 translate-y-8 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-500"}}
                                 [(mol.newsletter-form st)])
                         (if remix? remix-block links-block)])
        grid (vdom.h :div {:attrs {:class (atoms.cx (.. "relative z-10 w-full h-full grid grid-cols-12 gap-x-3 md:gap-x-8 items-center pt-24 pb-20 md:pt-32 md:pb-24 " atoms.grid.edge))}}
                     [plate-col right-col])]
    (vdom.h :section {:attrs {:data-slide "newsletter"
                              :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive)}}
            [grid])))

{: slide-layers : social-links : slide-newsletter}
