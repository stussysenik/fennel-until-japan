;; util.fnl — tiny immutable update helpers
;;
;; DOP: the db is plain data, never mutated. assoc / assoc-in /
;; update-in copy the touched path only — small tables, cheap
;; copies, zero aliasing surprises in tests.

(fn copy [t]
  (let [out {}]
    (each [k v (pairs t)] (tset out k v))
    out))

(fn assoc [t k v]
  (let [out (copy t)]
    (tset out k v)
    out))

(fn get-in [t path]
  (var cur t)
  (var ok? true)
  (each [_ k (ipairs path)]
    (if (and ok? (= (type cur) :table))
        (set cur (. cur k))
        (set ok? false)))
  (if ok? cur nil))

(fn assoc-in [t path v]
  (if (= 1 (length path))
      (assoc t (. path 1) v)
      (let [k (. path 1)
            sub (or (. t k) {})]
        (assoc t k (assoc-in sub [(table.unpack path 2)] v)))))

(fn update-in [t path f]
  (assoc-in t path (f (get-in t path))))

{: copy : assoc : get-in : assoc-in : update-in}
