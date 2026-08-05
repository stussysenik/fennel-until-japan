;; seed.fnl — one deterministic RNG for the whole deck
;; A 32-bit LCG. Seeded once per session; any sequence can be
;; reproduced from the seed alone. Property tests replay forever.

(local state {:seed 0x2F6E2B1})

(fn next-int []
  (let [n (math.floor (+ (* (% state.seed 4294967296) 1664525) 1013904223))]
    (set state.seed (% n 4294967296))
    state.seed))

(fn reset! [seed]
  (set state.seed (% (math.floor (or seed 0x2F6E2B1)) 4294967296))
  state.seed)

(fn rand [] ; [0, 1)
  (/ (next-int) 4294967296))

(fn rand-range [lo hi] ; [lo, hi)
  (+ lo (* (rand) (- hi lo))))

(fn pick [t] ; deterministic random element
  (. t (+ 1 (% (next-int) (length t)))))

(fn shuffle [t] ; Fisher-Yates, deterministic
  (local out (icollect [_ v (ipairs t)] v))
  (for [i (length out) 2 -1]
    (local j (+ 1 (% (next-int) i)))
    (local tmp (. out i))
    (tset out i (. out j))
    (tset out j tmp))
  out)

{: next-int : reset! : rand : rand-range : pick : shuffle}
