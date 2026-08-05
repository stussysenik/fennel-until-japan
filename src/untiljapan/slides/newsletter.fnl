;; slides/newsletter.fnl — slide III, the transmission
;; One editorial column, at rest: the word, the form, the place.
;; No captions explain the machine; the readout IS the work (R10).

(local atoms (require :untiljapan.atoms))
(local store (require :untiljapan.store))
(local vdom (require :untiljapan.vdom))
(local molecules (require :untiljapan.molecules))

(local slide-layers
       {:layout "relative w-full h-full overflow-hidden"
        :aesthetic "bg-base text-content"
        :interactive ""})

(fn slide-newsletter [st]
  (vdom.h :section {:attrs {:data-slide "newsletter"
                            :class (atoms.cx slide-layers.layout slide-layers.aesthetic slide-layers.interactive)}}
          [(vdom.h :div {:attrs {:class (atoms.cx "relative z-10 h-full w-full flex flex-col items-center justify-center text-center px-6 "
                                                  atoms.grid.edge)}}
                   [(vdom.h :p {:attrs {:class "font-mono text-[10px] tracking-[0.5em] uppercase text-brand/80 opacity-0 transition-all duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-200"}}
                            ["Transmission"])
                    (vdom.h :h2 {:attrs {:class "mt-6 font-serif text-4xl md:text-6xl xl:text-7xl tracking-tight uppercase text-content leading-tight opacity-0 translate-y-8 transition-all duration-[1100ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-300"}}
                             ["Stay Until Japan"])
                    (vdom.h :div {:attrs {:class "mt-12 w-full max-w-md opacity-0 translate-y-6 transition-all duration-[1000ms] ease-out [.slide-in-view_&]:opacity-100 [.slide-in-view_&]:translate-y-0 delay-500"}}
                             [(molecules.newsletter-form st)])
                    (vdom.h :p {:attrs {:class "mt-10 font-mono text-[9px] tracking-[0.4em] uppercase text-content/40 opacity-0 transition-opacity duration-1000 ease-out [.slide-in-view_&]:opacity-100 delay-[900ms]"}}
                             ["TOKYO ◉ — 35.6812° N · 139.7671° E"])])]))

{: slide-layers : slide-newsletter}
