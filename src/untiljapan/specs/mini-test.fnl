;; mini-test.fnl — cljs.test-flavored assertions, no framework
;;
;; A counter, deep equality, and pcall-protected test bodies. The
;; runner prints "N assertions, M failures, K errors." — the audit
;; gate parses exactly that line. Failures carry readable payloads
;; (tables are projected shallowly), so a red run is self-explanatory.

(local counters {:assertions 0 :failures 0 :errors 0})

(fn to-str [x]
  (if (= (type x) :table)
      (let [parts (icollect [k v (pairs x)] (.. (tostring k) "=" (to-str v)))]
        (.. "{" (table.concat parts " ") "}"))
      (tostring x)))

(fn deep=? [a b]
  (if (= (type a) (type b))
      (if (= (type a) :table)
          (let [ka (icollect [k _ (pairs a)] k)
                kb (icollect [k _ (pairs b)] k)]
            (and (= (length ka) (length kb))
                 (accumulate [ok true _ k (ipairs ka)]
                   (and ok (deep=? (. a k) (. b k))))))
          (= a b))
      false))

(fn is= [expected actual label]
  (set counters.assertions (+ counters.assertions 1))
  (if (deep=? expected actual)
      true
      (do
        (set counters.failures (+ counters.failures 1))
        (print (.. "FAIL " (or label "is=")
                   " — expected " (to-str expected)
                   ", got " (to-str actual)))
        false)))

(fn is-true [actual label]
  (is= true (not (not actual)) label))

(fn approx=? [a b eps label]
  (set counters.assertions (+ counters.assertions 1))
  (if (<= (math.abs (- a b)) (or eps 1e-9))
      true
      (do
        (set counters.failures (+ counters.failures 1))
        (print (.. "FAIL " (or label "approx=")
                   " — |" (to-str a) " - " (to-str b) "| > " (tostring (or eps 1e-9))))
        false)))

(fn run-test [test]
  (let [(ok? err) (pcall (. test :f))]
    (when (not ok?)
      (set counters.errors (+ counters.errors 1))
      (print (.. "ERROR in " (. test :name) ": " (to-str err))))))

(fn run-suite [tests]
  (each [_ t (ipairs tests)] (run-test t)))

(fn summary []
  (print (.. counters.assertions " assertions, "
             counters.failures " failures, "
             counters.errors " errors."))
  counters)

{: counters : to-str : deep=? : is= : is-true : approx=?
 : run-suite : summary}
