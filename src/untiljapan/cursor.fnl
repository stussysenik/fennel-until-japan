;; cursor.fnl — the pointer's memory, as data
;;
;; One clock drives every node; each node recalls the position of
;; the node before it at its own fixed decay rate, so all motion
;; reads as a single system:
;;
;;   pos += (target − pos) · (1 − e^(−λ·dt))
;;
;; λ is fixed per node — deterministic at any framerate. The leader
;; IS the pointer (zero lag — the hand never drifts); the halo and
;; six memory samples settle behind it. chain-step is pure, so the
;; trail's convergence is asserted headless; the host positions the
;; real divs.

(local deck (require :untiljapan.deck))
(local atoms (require :untiljapan.atoms))
(local vdom (require :untiljapan.vdom))

(local pointer-memory
       [{:id :leader :class "w-2 h-2 rounded-full bg-white mix-blend-difference" :ease 1.0}
        {:id :halo   :class "w-9 h-9 rounded-full border border-white/80 mix-blend-difference" :ease 0.45}
        {:id :m1     :class "w-1 h-1 rounded-full bg-brand/70" :ease 0.45}
        {:id :m2     :class "w-1 h-1 rounded-full bg-brand/55" :ease 0.32}
        {:id :m3     :class "w-1 h-1 rounded-full bg-brand/40" :ease 0.22}
        {:id :m4     :class "w-1 h-1 rounded-full bg-brand/28" :ease 0.15}
        {:id :m5     :class "w-1 h-1 rounded-full bg-brand/18" :ease 0.1}
        {:id :m6     :class "w-1 h-1 rounded-full bg-brand/10" :ease 0.07}])

(fn chain-step [nodes pointer dt gain]
  ;; nodes: {id {x y}}; returns the next node state plus the style
  ;; transforms the host applies. Pure: same input, same frame.
  (local out {})
  (var prev-x pointer.x)
  (var prev-y pointer.y)
  (each [_ node (ipairs pointer-memory)]
    (let [cur (or (. nodes node.id) {:x -100 :y -100})
          leader? (= node.id :leader)
          nx (if leader? pointer.x (deck.settle cur.x prev-x (* node.ease gain) dt))
          ny (if leader? pointer.y (deck.settle cur.y prev-y (* node.ease gain) dt))
          focus? (and pointer.hover?
                      (or leader? (= node.id :halo)))
          scale (if focus? (if leader? 1.6 0.5) 1.0)]
      (tset out node.id {:x nx :y ny :scale scale})
      (set prev-x nx)
      (set prev-y ny)))
  out)

(fn cursor-layer []
  ;; the vdom the host mounts: one absolutely-positioned node per
  ;; memory sample, found by data-node id
  (vdom.h "div" {:attrs {:class "fixed inset-0 z-[10000] pointer-events-none hidden md:block"}}
          (icollect [_ node (ipairs pointer-memory)]
            (vdom.h "div"
                    {:attrs {:data-node node.id
                             :class (atoms.cx "absolute top-0 left-0 will-change-transform" node.class)}}
                    []))))

{: pointer-memory : chain-step : cursor-layer}
