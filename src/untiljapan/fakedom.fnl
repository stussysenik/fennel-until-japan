;; fakedom.fnl — the browser, as a recordable table
;;
;; Tests never see a browser. They see this: a fake host that
;; answers host-call with canned, deterministic values and appends
;; every request to a log. Assertions are then *provences*: after a
;; dispatch + advance, the machine must have asked the host to
;; (class :dark), (audio :start 0.6), (log "UJ-LP-HERO") — or it
;; didn't, and the test fails.
;;
;; The fake is also a deterministic clock: :now advances by the
;; frame delta the test feeds, so timing behavior (dispatch-later,
;; settle animation) is asserted in wall-clock terms.

(local json (require :untiljapan.json))

(fn create []
  {:log []
   :clock 0
   :viewport {:w 1440 :h 900 :dpr 2}
   :media {:prefers-reduced-motion false}
   :accent "168, 85, 247"
   :audio {:running? false}
   :spectrum-data nil
   :texture nil})

(fn set-clock! [fake t]
  (tset fake :clock t))

(fn tick! [fake dt]
  (set fake.clock (+ fake.clock dt)))

(fn handle [fake name args]
  (let [entry {:op name :args args :at fake.clock}]
    (table.insert fake.log entry)
    (case name
      :now (json.encode {:ok true :data fake.clock})
      :viewport (json.encode {:ok true :data fake.viewport})
      :media (json.encode {:ok true :data fake.media})
      :accent (json.encode {:ok true :data fake.accent})
      :log (json.encode {:ok true :data nil})
      :class (json.encode {:ok true :data nil})
      :apply-ops (json.encode {:ok true :data (length (. (or (. args 1) {}) :ops))})
      :canvas-texture (do (tset fake :texture (. args 1)) (json.encode {:ok true :data true}))
      :canvas-visualizer (json.encode {:ok true :data true})
      :audio-start (do (tset fake.audio :running? true) (json.encode {:ok true :data true}))
      :audio-stop (do (tset fake.audio :running? false) (json.encode {:ok true :data true}))
      :audio-volume (json.encode {:ok true :data true})
      :audio-switch (json.encode {:ok true :data true})
      :audio-spectrum (if fake.spectrum-data
                          (json.encode {:ok true :data fake.spectrum-data})
                          (json.encode {:ok true :data nil}))
      :newsletter (json.encode {:ok true :data {:queued true}})
      _ (json.encode {:ok false :error (.. "fakedom: unknown op " name)}))))

(fn pump [fake t]
  ;; the fake's frame pump: advance the clock, return no ops
  (tick! fake t)
  (json.encode {:ok true :ops []}))

(fn install! [fake]
  ;; wires the fake into host.fnl
  (let [host (require :untiljapan.host)
        call (fn [name args] (handle fake name args))
        pump-fn (fn [t] (pump fake t))]
    (host.install! call pump-fn)
    fake))

(fn log-ops [fake]
  (icollect [_ e (ipairs fake.log)] e.op))

(fn log-count [fake op]
  (length (icollect [_ e (ipairs fake.log)] (when (= e.op op) e))))

(fn last-args [fake op]
  (var out nil)
  (each [_ e (ipairs fake.log)]
    (when (= e.op op) (set out e.args)))
  out)

{: create : set-clock! : tick! : install! : log-ops : log-count : last-args}
