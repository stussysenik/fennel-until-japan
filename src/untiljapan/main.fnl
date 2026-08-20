;; main.fnl — the browser entry, thin by design
;;
;; Everything the browser does that the tests can also prove lives in
;; pump.fnl; this file is only the three seams: the cfunction bridge,
;; the store bootstrap, and the frame clock. Nothing here is testable
;; headless, so there is almost nothing here.

(local json (require :untiljapan.json))
(local host (require :untiljapan.host))
(local store (require :untiljapan.store))
(local events (require :untiljapan.events))
(local subs (require :untiljapan.subs))
(local pump (require :untiljapan.pump))
(local texture (require :untiljapan.texture))

(local __host-call (. _G :__host_call))
(local __host-pump (. _G :__host_pump))

(local st (store.create-store))
(events.reg-fx! st)
(events.reg-events! st)
(subs.reg-subs! st)
(host.install! (fn [name args] (__host-call name (json.encode args)))
               (fn [t] (__host-pump t)))
(store.dispatch! st :initialize-db)
(store.process! st)
(texture.paint! 42)

(var prev-t nil)
(global deck_pump
  (fn [t]
    (let [dt (if prev-t (math.min 0.1 (math.max 0 (- t prev-t))) 0)]
      (set prev-t t)
      (pump.frame st dt (host.pump! t)))))

{: st}
