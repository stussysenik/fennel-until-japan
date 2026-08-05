;; host.fnl — the seam between the pure machine and the world
;;
;; The host protocol is the thesis made concrete: the entire browser
;; experience is a pure function of (state, host events, time), where
;; the host is a small, versioned vocabulary of operations. In the
;; browser the host is implemented in JS (fengari's side of the
;; bridge). In tests the host is a Lua fake — fakedom.fnl — that
;; records every operation into a log. Same VM, same protocol, same
;; assertions: `npm test` proves the behavior the browser will show.
;;
;; Protocol, both directions, is JSON strings:
;;   Lua → JS   host_call("viewport")       → {"ok":true,"data":{...}}
;;   JS → Lua   pump(t)                     → {"ok":true,"ops":[...]}
;;
;; Operations are registered by the bootstrap with a simple table;
;; host-call is pure dispatch. No operation is performed by the
;; machine itself — only requested. The machine never touches the
;; DOM directly; it renders vdom and hands the patch to the host.

(local json (require :untiljapan.json))

(local impl {:enabled? false :call nil :pump nil})

(fn install! [call-fn pump-fn]
  (set impl.enabled? true)
  (set impl.call call-fn)
  (set impl.pump pump-fn)
  impl)

(fn uninstall! []
  (set impl.enabled? false)
  (set impl.call nil)
  (set impl.pump nil))

(fn host-call [name ...]
  ;; Returns the decoded data payload. Errors raise — a missing host
  ;; is a hard failure, not a silent fallback: an untested integration
  ;; point is a bug waiting for a browser.
  (when (not impl.enabled?)
    (error (.. "host-call: no host installed (name=" name ")")))
  (let [args [...]]
    (when (= (type impl.call) :function)
      (let [payload (impl.call name args)]
        (if payload
            (. (json.decode payload) :data)
            nil)))))

(fn pump! [t]
  (when (and impl.enabled? (not= nil impl.pump))
    (let [payload (impl.pump t)]
      (if payload (. (json.decode payload) :ops) []))))

{: install! : uninstall! : host-call : pump!}
