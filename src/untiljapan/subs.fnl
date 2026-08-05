;; subs.fnl — pure selectors, registered into the store
;;
;; The view reads state through these and nothing else; selectors
;; are the only interface between app-db and the render layer.

(local store (require :untiljapan.store))
(local util (require :untiljapan.util))

(fn reg-subs! [st]
  (-> st
      (store.reg-sub! :active-slide (fn [db _] db.active-slide))
      (store.reg-sub! :slides (fn [db _] db.slides))
      (store.reg-sub! :slide-count (fn [db _] (length db.slides)))
      (store.reg-sub! :active-slide-index
                      (fn [db _]
                        (var idx 0)
                        (each [i s (ipairs db.slides)]
                          (when (= s.id db.active-slide) (set idx (- i 1))))
                        idx))
      (store.reg-sub! :newsletter (fn [db _] db.newsletter))
      (store.reg-sub! :newsletter-status (fn [db _] (util.get-in db [:newsletter :status])))
      (store.reg-sub! :audio-state (fn [db _] db.audio))
      (store.reg-sub! :audio-playing? (fn [db _] (util.get-in db [:audio :playing?])))
      (store.reg-sub! :theme (fn [db _] db.theme))
      (store.reg-sub! :color-mode (fn [db _] db.color-mode))
      (store.reg-sub! :pitch-panel (fn [db _] db.pitch-panel))
      (store.reg-sub! :transition (fn [db _] db.transition))
      (store.reg-sub! :remix? (fn [db _] db.remix?))))

{: reg-subs!}
