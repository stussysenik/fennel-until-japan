;; json.fnl — deterministic JSON for the host protocol
;; The bridge speaks JSON strings; this module is the Lua half.
;; Map keys are sorted on encode so identical data yields identical
;; bytes across runs (the determinism contract).

(fn array? [t]
  (var n 0)
  (var is-array true)
  (each [k (pairs t)]
    (if (and (= (type k) :number) (= k (math.floor k)) (> k 0))
        (set n (math.max n k))
        (set is-array false)))
  (and is-array (= n (length t))))

(fn encode-value [v acc]
  (let [ty (type v)]
    (if (= ty :string) (table.insert acc (string.format "%q" v))
        (= ty :number) (table.insert acc (tostring v))
        (= ty :boolean) (table.insert acc (if v "true" "false"))
        (= ty :table)
        (if (array? v)
            (do
              (table.insert acc "[")
              (var i 1)
              (while (not= (. v i) nil)
                (when (> i 1) (table.insert acc ","))
                (encode-value (. v i) acc)
                (set i (+ i 1)))
              (table.insert acc "]"))
            (do
              (table.insert acc "{")
              (local keys [])
              (each [k (pairs v)]
                (when (not= (type k) :number) (table.insert keys k)))
              (table.sort keys (fn [a b] (< (tostring a) (tostring b))))
              (var first? true)
              (each [_ k (ipairs keys)]
                (when (not first?) (table.insert acc ","))
                (set first? false)
                (table.insert acc (string.format "%q" (tostring k)))
                (table.insert acc ":")
                (encode-value (. v k) acc))
              (table.insert acc "}")))
        (table.insert acc "null"))))

(fn encode [v]
  (let [acc []]
    (encode-value v acc)
    (table.concat acc)))

;; ── decoder ─────────────────────────────────────────────────────

(local parse-string
       (fn [s i]
         (let [out []]
           (var j i)
           (var done? false)
           (while (not done?)
             (let [c (s:sub j j)]
               (if (= c "\"") (set done? true)
                   (= c "\\")
                   (let [e (s:sub (+ j 1) (+ j 1))]
                     (table.insert out
                                   (if (= e "n") "\n"
                                       (= e "t") "\t"
                                       (= e "r") "\r"
                                       (= e "u") (string.char (tonumber (s:sub (+ j 2) (+ j 5)) 16))
                                       e))
                     (set j (+ j 2)))
                   (do (table.insert out c) (set j (+ j 1))))))
           (values (table.concat out) (+ j 1)))))

(var parse-value nil)

(fn parse-array [s i t]
  (let [c (s:sub i i)]
    (if (= c "]")
        (values t (+ i 1))
        (let [(v i) (parse-value s i)]
          (table.insert t v)
          (let [c (s:sub i i)]
            (if (= c ",") (parse-array s (+ i 1) t)
                (values t (+ i 1))))))))

(fn parse-object [s i t]
  (let [c (s:sub i i)]
    (if (= c "}")
        (values t (+ i 1))
        (let [(k i) (parse-string s (+ i 1))
              _ (assert (= (s:sub i i) ":"))
              (v i) (parse-value s (+ i 1))]
          (tset t k v)
          (let [c (s:sub i i)]
            (if (= c ",") (parse-object s (+ i 1) t)
                (values t (+ i 1))))))))

(set parse-value
       (fn [s i]
         (let [c (s:sub i i)]
            (if (= c "{")
                (let [(t pos) (parse-object s (+ i 1) {})]
                  (values t pos))
                (= c "[")
                (let [(t pos) (parse-array s (+ i 1) [])]
                  (values t pos))
               (= c "\"")
               (parse-string s (+ i 1))
               (= c "t") (values true (+ i 4))
               (= c "f") (values false (+ i 5))
               (= c "n") (values nil (+ i 4))
               (let [n (s:match "^(%-?%d+%.?%d*[eE]?[%+%-]?%d*)" i)]
                 (values (tonumber n) (+ i (length n))))))))

(fn decode [s]
  (let [(v _) (parse-value s 1)]
    v))

{: encode : decode}
