;; events.fnl — the transition machine, as registered handlers
;;
;; Port of the CLJS events.cljs into explicit registrations: the
;; factory registers these into the store the browser and the tests
;; share. Every handler is pure — given (db, arg) it returns the new
;; db or an effects map; side effects are fx requests the store runs.

(local util (require :untiljapan.util))
(local deck (require :untiljapan.deck))
(local audio (require :untiljapan.audio))
(local palette (require :untiljapan.palette))
(local db (require :untiljapan.db))
(local store (require :untiljapan.store))
(local host (require :untiljapan.host))

;; ── fx — the only side effects the machine may ask for ───────────
(fn reg-fx! [st]
  (-> st
      (store.reg-fx! :theme/set-class
                     (fn [_ theme]
                       (host.host-call :class {:add (if (= theme :dark) "dark")
                                               :remove (if (= theme :dark) nil "dark")})
                       (palette.invalidate!)))
      (store.reg-fx! :color-mode/set-class
                     (fn [_ mode]
                       (host.host-call :class {:add (if (= mode :chroma) "chroma")
                                               :remove (if (= mode :chroma) nil "chroma")})
                       (palette.invalidate!)))
      (store.reg-fx! :audio/play-switch-sound
                     (fn [_ _] (audio.play-switch-sound!)))
      (store.reg-fx! :audio/engine-toggle
                     (fn [_ arg]
                       (let [playing? (. arg 1) volume (. arg 2)]
                         (if playing? (audio.start! volume) (audio.stop!)))))
      (store.reg-fx! :audio/engine-volume
                     (fn [_ v] (audio.set-volume! v)))))

;; ── events ───────────────────────────────────────────────────────
(fn reg-events! [st]
  (-> st
      (store.reg-event! :initialize-db
                        (fn [_ _]
                          {:db db.default-db
                           :fx [[:theme/set-class db.default-db.theme]
                                [:color-mode/set-class db.default-db.color-mode]]}))
      (store.reg-event! :theme/toggle
                        (fn [db _]
                          (let [new-theme (if (= db.theme :dark) :light :dark)]
                            {:db (util.assoc db :theme new-theme)
                             :fx [[:theme/set-class new-theme]]})))
      (store.reg-event! :color-mode/toggle
                        (fn [db _]
                          (let [new-mode (if (= db.color-mode :mono) :chroma :mono)]
                            {:db (util.assoc db :color-mode new-mode)
                             :fx [[:color-mode/set-class new-mode]]})))
      (store.reg-event! :set-active-slide
                        (fn [db id] (util.assoc db :active-slide id)))
      (store.reg-event! :carousel/go-to
                        (fn [db arg]
                          ;; arg: {:id slide :at clock} from the
                          ;; dispatcher, or a bare id where the clock
                          ;; is unknown — the fold then sits out and
                          ;; the class flip carries the arrival
                          (let [id (if (= (type arg) :table) arg.id arg)
                                at (if (= (type arg) :table) arg.at nil)
                                status (util.get-in db [:transition :status])]
                            (if (deck.can-navigate? db.active-slide status id)
                                {:db (-> db
                                         (util.assoc-in [:transition :status] :switching)
                                         (util.assoc-in [:transition :from] db.active-slide)
                                         (util.assoc-in [:transition :to] id)
                                         (util.assoc-in [:transition :dir]
                                                        (deck.fold-dir db.slides db.active-slide id))
                                         (util.assoc-in [:transition :started-at] at))
                                 :fx [[:audio/play-switch-sound nil]]
                                 :dispatch-later [{:ms (* 1000 deck.transition-windows.out)
                                                   :dispatch [:carousel/resolve-navigation id]}]}
                                {}))))
      (store.reg-event! :carousel/resolve-navigation
                        (fn [db id]
                          {:db (-> db
                                   (util.assoc :active-slide id)
                                   (util.assoc-in [:transition :status] :resolving))
                           :dispatch-later [{:ms (* 1000 deck.transition-windows.in)
                                             :dispatch [:carousel/finish-navigation]}]}))
      (store.reg-event! :carousel/finish-navigation
                        (fn [db _]
                          (util.assoc-in db [:transition :status] :idle)))
      (store.reg-event! :carousel/next
                        (fn [db arg]
                          (let [idx (deck.neighbor-index db.slides db.active-slide 1)
                                id (. (. db.slides (+ idx 1)) :id)
                                at (and (= (type arg) :table) arg.at)]
                            {:dispatch [:carousel/go-to {:id id :at at}]})))
      (store.reg-event! :carousel/prev
                        (fn [db arg]
                          (let [idx (deck.neighbor-index db.slides db.active-slide -1)
                                id (. (. db.slides (+ idx 1)) :id)
                                at (and (= (type arg) :table) arg.at)]
                            {:dispatch [:carousel/go-to {:id id :at at}]})))
      (store.reg-event! :newsletter/email-changed
                        (fn [db email]
                          (util.assoc-in db [:newsletter :email] email)))
      (store.reg-event! :newsletter/submit
                        (fn [db _]
                          {:db (util.assoc-in db [:newsletter :status] :loading)
                           :dispatch-later [{:ms 1000 :dispatch [:newsletter/submit-success]}]}))
      (store.reg-event! :newsletter/submit-success
                        (fn [db _]
                          (util.assoc-in db [:newsletter :status] :success)))
      (store.reg-event! :newsletter/reset
                        (fn [db _]
                          (-> db
                              (util.assoc-in [:newsletter :status] :idle)
                              (util.assoc-in [:newsletter :email] ""))))
      (store.reg-event! :audio/toggle
                        (fn [db _]
                          (let [playing? (not (util.get-in db [:audio :playing?]))]
                            {:db (util.assoc-in db [:audio :playing?] playing?)
                             :fx [[:audio/engine-toggle
                                   [playing? (util.get-in db [:audio :volume])]]]})))
      (store.reg-event! :audio/set-volume
                        (fn [db v]
                          (let [cv (deck.clamp-volume v)]
                            {:db (util.assoc-in db [:audio :volume] cv)
                             :fx [[:audio/engine-volume cv]]})))
      (store.reg-event! :pitch-panel/toggle
                        (fn [db key]
                          (util.update-in db [:pitch-panel key] (fn [v] (not v)))))
      (store.reg-event! :remix/toggle
                        (fn [db _]
                          (util.update-in db [:remix?] (fn [v] (not v)))))))

{: reg-fx! : reg-events!}
