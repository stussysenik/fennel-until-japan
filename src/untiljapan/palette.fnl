;; palette.fnl — one source of truth for the accent ink
;;
;; The grade lives in --c-accent on the root (R9). Painters sample it
;; through this one reader; the value is cached and invalidated by
;; the theme/grade toggles so painters never go stale. The host reads
;; the computed style; the fake answers deterministically.

(local host (require :untiljapan.host))

(local cache {:value nil})

(fn accent-rgb []
  (or cache.value
      (let [v (host.host-call :accent)]
        (set cache.value (or v "168, 85, 247"))
        cache.value)))

(fn invalidate! []
  (set cache.value nil))

{: accent-rgb : invalidate!}
