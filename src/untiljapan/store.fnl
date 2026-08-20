;; store.fnl — a re-frame-shaped store, as data
;;
;; Re-frame is a pattern, not a dependency. The store is an explicit
;; table (DOP: code and data separate) with four registries:
;;
;;   handlers  — pure event functions: (fn [db arg] db | effects-map)
;;   fx        — side-effect functions: (fn [st arg])
;;   subs      — pure selectors: (fn [db args...])
;;   later     — scheduled events: {:at clock :ev event}
;;
;; Events are applied FIFO. `advance!` is the ONLY place the clock
;; moves and the only place effects fire — the whole app's side
;; effects are therefore a pure function of (queued events, dt).
;; Tests exploit exactly that: they drive the same store the browser
;; does, with synthetic events and synthetic clocks.
;;
;; An event handler returns either:
;;   a db table                    — the new state (immutable update)
;;   an effects map                — {:db ... :fx [...] :dispatch-later [...]}
;;   {}                            — re-frame's no-op: nothing changes
;; Missing :db in an effects map means "db unchanged". Dispatch loops
;; are impossible to hang: a runaway dispatch chain trips the loop
;; guard and fails loudly.

(local max-iterations 4096)

(fn create-store []
  {:handlers {}
   :fx {}
   :subs {}
   :db nil
   :clock 0.0
   :queue []
   :later []
   :processed 0})

;; ── registries ──────────────────────────────────────────────────
(fn reg-event! [st id handler]
  (tset st.handlers id handler)
  st)

(fn reg-fx! [st id fx-fn]
  (tset st.fx id fx-fn)
  st)

(fn reg-sub! [st id sub-fn]
  (tset st.subs id sub-fn)
  st)

(fn set-db! [st db]
  (tset st :db db)
  st)

;; ── dispatch ────────────────────────────────────────────────────
(fn dispatch! [st ev]
  ;; ev: [id arg] or a bare id
  (table.insert st.queue ev)
  st)

(fn dispatch-later! [st ms ev]
  ;; the clock is seconds — pump(t) brings performance.now()/1000 —
  ;; while events speak milliseconds; the seam converts, so a 750ms
  ;; window is a 750ms window in the browser, not 750 seconds
  (table.insert st.later {:at (+ st.clock (/ ms 1000)) :ev ev})
  st)

;; ── effects machinery ───────────────────────────────────────────
(fn effects-map? [result]
  ;; a db table never carries these keys and is never empty in this
  ;; deck; {} is re-frame's no-op
  (and (= (type result) :table)
       (or (= nil (next result))
           (not= nil (. result :db))
           (not= nil (. result :fx))
           (not= nil (. result :dispatch-later))
           (not= nil (. result :dispatch)))))

(fn run-fx! [st fx]
  (each [_ eff (ipairs (or fx []))]
    (let [fx-fn (. st.fx (. eff 1))]
      (when fx-fn
        (fx-fn st (. eff 2))))))

(fn schedule-later! [st dl]
  (each [_ item (ipairs (or dl []))]
    (if (. item :ms)
        (dispatch-later! st (. item :ms) (. item :dispatch))
        (dispatch-later! st (. item 1) (. item 2)))))

(fn apply-effect [st result]
  (when (not (effects-map? result))
    (set st.db result))
  (when (not= nil (. result :db))
    (set st.db (. result :db)))
  (run-fx! st (. result :fx))
  (schedule-later! st (. result :dispatch-later))
  (when (not= nil (. result :dispatch))
    (dispatch-later! st 0 (. result :dispatch))))

;; ── frame machinery — the only place the clock moves ────────────
(fn due-later->queue! [st]
  (var moved false)
  (local due {})
  (local keep {})
  (each [_ item (ipairs st.later)]
    (if (<= item.at st.clock)
        (do (table.insert due item.ev) (set moved true))
        (table.insert keep item)))
  (when moved
    (set st.later keep)
    (each [_ ev (ipairs due)] (table.insert st.queue ev))))

(fn process! [st]
  ;; Flush the queue once; 0ms dispatch-later drains in the same pass
  ;; (re-frame's dispatch→queue semantics, in one place).
  (var iterations 0)
  (while (and (> (length st.queue) 0) (< iterations max-iterations))
    (set iterations (+ iterations 1))
    (let [ev (table.remove st.queue 1)
          id (if (= (type ev) :table) (. ev 1) ev)
          arg (if (= (type ev) :table) (. ev 2) nil)
          handler (. st.handlers id)]
      (when handler
        (apply-effect st (handler st.db arg)))
      (set st.processed (+ st.processed 1))
      (due-later->queue! st)))
  (when (>= iterations max-iterations)
    (error "store: dispatch loop guard tripped — runaway event chain"))
  st)

(fn advance! [st dt]
  (set st.clock (+ st.clock dt))
  (due-later->queue! st)
  (process! st)
  st)

;; ── queries ─────────────────────────────────────────────────────
(fn sub! [st id ...]
  (let [sub-fn (. st.subs id)]
    (when sub-fn
      (sub-fn st.db ...))))

{: create-store : reg-event! : reg-fx! : reg-sub! : set-db!
 : dispatch! : dispatch-later! : advance! : process! : sub!
 : max-iterations}
