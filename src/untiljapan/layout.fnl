;; layout.fnl — the research engine
;;
;; Layout as a pure function of (constraints, content) → geometry;
;; rendering as projection; tests as proof. Three layers:
;;
;;   1. grid-12          — closed-form 12-column geometry.
;;   2. solve-equalities — Gaussian elimination for equality systems.
;;   3. simplex          — a compact, deterministic linear solver
;;                          (Cassowary-lite): two-phase, Bland's rule,
;;                          so results reproduce byte-for-byte.
;;
;; The deck's chrome frame is laid out by this engine: chrome-rects
;; solves the R2 no-overlap contract for nav / counter / console /
;; progress at any viewport; the renderer projects the solved rects.
;; Tests sweep a viewport matrix and assert the solved geometry never
;; overlaps. Below the breakpoint where the system is infeasible, the
;; renderer falls back to CSS layout — a graceful, documented
;; degradation. "Constraints yield, never lie."

(local EPS 1e-9)

;; ── 1. grid-12 ──────────────────────────────────────────────────
(fn grid-12 [frame]
  ;; frame {:x0 :x1 :gap} → 12 columns {start end center}
  (let [total (- (. frame :x1) (. frame :x0))
        gap (. frame :gap)
        cw (/ (- total (* 11 gap)) 12)]
    (fcollect [i 1 12]
      (let [s (+ (. frame :x0) (* (- i 1) (+ cw gap)))]
        {:start s :end (+ s cw) :center (+ s (/ cw 2))}))))

;; ── 2. solve-equalities (Gaussian elimination) ───────────────────
;; equations: list of {:coefs [a...] :b b} — square system expected.
(fn solve-equalities [eqs]
  (let [n (length eqs)
        m (fcollect [i 1 n]
             (fcollect [j 1 n] (tonumber (or (. (. eqs i) :coefs j) 0))))
        b (fcollect [i 1 n] (tonumber (. eqs i :b)))]
    (for [col 1 n]
      (var best col)
      (for [r (+ col 1) n]
        (when (> (math.abs (. m r col)) (math.abs (. m best col)))
          (set best r)))
      (when (< (math.abs (. m best col)) EPS)
        (error "singular system"))
      (when (not= best col)
        (let [tmp (. m col)] (tset m col (. m best)) (tset m best tmp))
        (let [tmp (. b col)] (tset b col (. b best)) (tset b best tmp)))
      (let [piv (. m col col)]
        (for [r 1 n]
          (when (not= r col)
            (let [f (/ (. m r col) piv)]
              (when (not= f 0.0)
                (for [c 1 n] (tset m r c (- (. m r c) (* f (. m col c)))))
                (tset b r (- (. b r) (* f (. b col))))))))))
    (fcollect [i 1 n]
      (/ (. b i) (. m i i)))))

;; ── 3. simplex (Cassowary-lite) ──────────────────────────────────
;; Standard form: minimize c·x subject to A·x = b, x ≥ 0.
;; Input problem:
;;   {:vars  [names...]
;;    :constraints [{:coefs [a...] :b b :op "<=" | ">=" | "="}]
;;    :objective [c...]}
;; Returns {:ok bool :phase1 number :opt number :values {name → number}}.

(local tableau
       (fn [m cols]
         (fcollect [i 1 m] (fcollect [j 1 cols] 0.0))))

(fn canonicalize! [tbl rhs basis cost m cols]
  ;; zero the reduced cost of every basic column
  (for [i 1 m]
    (let [bj (. basis i)
          c (. cost bj)]
      (when (and (>= bj 1) (<= bj cols) (not= c 0.0))
        (for [j 1 cols]
          (tset cost j (- (. cost j) (* c (. tbl i j)))))))))

(fn iterate! [tbl rhs basis cost m cols is-basic blocked]
  ;; Dantzig with Bland's rule: smallest entering index; among
  ;; min-ratio rows, the one whose leaving variable has the smallest
  ;; index. Deterministic: the same tableau yields the same pivot
  ;; sequence, every run. Flag-based control flow — AOT-compiled Lua
  ;; must be self-contained (no runtime globals for nested break).
  ;; `blocked` marks columns that must never re-enter the basis
  ;; (Phase II: the artificial columns — otherwise their negative
  ;; reduced costs would pivot them back in and undo Phase I).
  (var running true)
  (while running
    ;; entering: smallest non-basic, unblocked column with negative cost
    (var enter nil)
    (var j 1)
    (while (and (not enter) (<= j cols))
      (when (and (not (. is-basic j))
                 (not (. blocked j))
                 (< (. cost j) (- EPS)))
        (set enter j))
      (set j (+ j 1)))
    (if (not enter)
        (set running false)
        (do
          (var leave nil)
          (var best-ratio nil)
          (var best-basic nil)
          (for [i 1 m]
            (let [a (. tbl i enter)]
              (when (> a EPS)
                (let [ratio (/ (. rhs i) a)
                      bj (. basis i)]
                  (when (or (not best-ratio)
                            (< ratio best-ratio)
                            (and (= ratio best-ratio) (< bj best-basic)))
                    (set best-ratio ratio)
                    (set best-basic bj)
                    (set leave i))))))
          (if (not leave)
              (set running false) ; unbounded — feasible, unbounded objective
              (do
                (let [old (. basis leave)
                      piv (. tbl leave enter)]
                  (for [k 1 cols] (tset tbl leave k (/ (. tbl leave k) piv)))
                  (tset rhs leave (/ (. rhs leave) piv))
                  (for [i2 1 m]
                    (when (not= i2 leave)
                      (let [f (. tbl i2 enter)]
                        (when (not= f 0.0)
                          (for [k 1 cols]
                            (tset tbl i2 k (- (. tbl i2 k) (* f (. tbl leave k)))))
                          (tset rhs i2 (- (. rhs i2) (* f (. rhs leave))))))))
                  (let [ce (. cost enter)]
                    (when (not= ce 0.0)
                      (for [k 1 cols]
                        (tset cost k (- (. cost k) (* ce (. tbl leave k)))))))
                  (tset basis leave enter)
                  (tset is-basic old false)
                  (tset is-basic enter true))))))))

(fn simplex [prob]
  (let [n (length prob.vars)
        cons prob.constraints
        m (length cons)
        cols (+ n m m) ; originals + slacks/surpluses + artificials
        tbl (tableau m cols)
        rhs (fcollect [i 1 m] 0.0)
        basis (fcollect [i 1 m] 0)
        art-col (fcollect [i 1 m] 0)
        phase1 (fcollect [j 1 cols] 0.0)
        is-basic (fcollect [j 1 cols] false)]
    (each [i c (ipairs cons)]
      (let [b (tonumber (. c :b))
            op (. c :op)]
        (each [j v (ipairs (. c :coefs))]
          (tset tbl i j (tonumber v)))
        (if (= op :<=)
            (do (tset tbl i (+ n i) 1.0)
                (tset basis i (+ n i)))
            (= op :>=)
            (do (tset tbl i (+ n i) -1.0)  ; surplus
                (tset tbl i (+ n m i) 1.0) ; artificial
                (tset art-col i (+ n m i))
                (tset phase1 (+ n m i) 1.0)
                (tset basis i (+ n m i)))
            (do (tset tbl i (+ n m i) 1.0) ; artificial
                (tset art-col i (+ n m i))
                (tset phase1 (+ n m i) 1.0)
                (tset basis i (+ n m i))))
        (tset rhs i b)))
    (each [_ bj (ipairs basis)] (tset is-basic bj true))
    (local blocked-none (fcollect [j 1 cols] false))
    ;; Phase I — minimize the artificial sum; infeasible if it can't
    ;; reach zero.
    (canonicalize! tbl rhs basis phase1 m cols)
    (iterate! tbl rhs basis phase1 m cols is-basic blocked-none)
    (var phase1-opt 0.0)
    (for [i 1 m]
      (when (and (> (. art-col i) 0) (= (. basis i) (. art-col i)))
        (set phase1-opt (+ phase1-opt (. rhs i)))))
    (if (> phase1-opt EPS)
        {:ok false :phase1 phase1-opt :opt nil :values nil}
        (do
          ;; Phase II — original objective; artificial columns cost zero.
          (local cost (fcollect [j 1 cols] 0.0))
          (each [j c (ipairs prob.objective)]
            (when (and c (>= j 1) (<= j n))
              (tset cost j (tonumber c))))
          (local blocked-art (fcollect [j 1 cols] false))
          (for [i 1 m]
            (when (> (. art-col i) 0)
              (tset blocked-art (. art-col i) true)))
          (canonicalize! tbl rhs basis cost m cols)
          (iterate! tbl rhs basis cost m cols is-basic blocked-art)
          (local sol-values {})
          (each [j name (ipairs prob.vars)]
            (tset sol-values name 0.0)
            (for [i 1 m]
              (when (= (. basis i) j)
                (tset sol-values name (. rhs i)))))
          (var opt 0.0)
          (each [j c (ipairs prob.objective)]
            (when c (set opt (+ opt (* (tonumber c) (. sol-values (. prob.vars j)))))))
          {:ok true :phase1 phase1-opt :opt opt :values sol-values}))))

;; ── 4. chrome-rects — the frame furniture as constraints ─────────
;; Solves the R2 no-overlap contract at any viewport. Blocks:
;;   nav     — full-width strip along the top
;;   counter — bottom-left, sitting on the console
;;   console — full-width strip along the bottom
;;   progress— thin strip riding the console's top border
;; The objective minimizes the counter's width: the solver reports
;; the smallest width at which the R2 contract still holds. If the
;; viewport is too small, the system is infeasible → {:ok false} and
;; the renderer falls back to the CSS layout.
(fn chrome-rects [viewport]
  (let [{: w : h : edge : nav-h : console-h : counter-h : progress-h
         : min-counter-w : min-cell-w : gap} viewport
        ew (or edge 80)
        nh (or nav-h 64)
        ch (or console-h 48)
        cth (or counter-h 40)
        ph (or progress-h 2)
        mcw (or min-counter-w 240)
        mcelw (or min-cell-w 320)
        g (or gap 24)
        problem {:vars ["nav-x" "nav-y" "nav-w" "nav-h"
                        "cnt-x" "cnt-y" "cnt-w" "cnt-h"
                        "cel-x" "cel-y" "cel-w" "cel-h"
                        "prg-x" "prg-y" "prg-w" "prg-h"]
                 :constraints [{:coefs [1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0] :b 0 :op "="}
                               {:coefs [0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0] :b 0 :op "="}
                               {:coefs [0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0] :b w :op "="}
                               {:coefs [0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0] :b nh :op "="}
                               {:coefs [0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0] :b ew :op "="}
                               {:coefs [0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0] :b (- h ch cth ph) :op "="}
                               {:coefs [0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0] :b cth :op "="}
                               {:coefs [0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0] :b mcw :op ">="}
                               {:coefs [0 0 0 0 1 0 1 0 -1 0 0 0 0 0 0 0] :b (- g) :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0] :b (- h ch) :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0] :b ch :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0] :b mcelw :op ">="}
                               {:coefs [0 0 0 0 0 0 0 0 1 0 1 0 0 0 0 0] :b (- w ew) :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0] :b 0 :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0] :b (- h ch ph) :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 0] :b w :op "="}
                               {:coefs [0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1] :b ph :op "="}]
                 :objective [0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0]}
        sol (simplex problem)]
    (if (not (. sol :ok))
        {:ok false}
        (let [v (. sol :values)
              rects [{:id :nav :x (. v "nav-x") :y (. v "nav-y")
                      :w (. v "nav-w") :h (. v "nav-h")}
                     {:id :counter :x (. v "cnt-x") :y (. v "cnt-y")
                      :w (. v "cnt-w") :h (. v "cnt-h")}
                     {:id :console :x (. v "cel-x") :y (. v "cel-y")
                      :w (. v "cel-w") :h (. v "cel-h")}
                     {:id :progress :x (. v "prg-x") :y (. v "prg-y")
                      :w (. v "prg-w") :h (. v "prg-h")}]
              min-counter (math.max mcw (math.min mcw (math.max 0 (. v "cnt-w"))))]
          {:ok true :rects rects
           :counter-w (. v "cnt-w")
           :console-w (. v "cel-w")
           :opt (. sol :opt)}))))

(fn rect-overlap? [a b]
  (and (< (. a :x) (+ (. b :x) (. b :w)))
       (< (. b :x) (+ (. a :x) (. a :w)))
       (< (. a :y) (+ (. b :y) (. b :h)))
       (< (. b :y) (+ (. a :y) (. a :h)))))

(fn no-overlaps? [rects]
  (var clean? true)
  (each [i a (ipairs rects)]
    (each [j b (ipairs rects)]
      (when (and (< i j) (rect-overlap? a b))
        (set clean? false))))
  clean?)

(fn rect-in-viewport? [r vw vh]
  (and (>= (. r :x) (- EPS)) (>= (. r :y) (- EPS))
       (<= (+ (. r :x) (. r :w)) (+ vw EPS))
       (<= (+ (. r :y) (. r :h)) (+ vh EPS))))

;; ── 5. render-ascii — solved geometry as visible proof ───────────
(fn render-ascii [rects cols rows]
  (let [grid (fcollect [y 1 rows] (fcollect [x 1 cols] "·"))
        label (fn [id] (string.sub id 1 1))]
    (each [_ r (ipairs rects)]
      (let [x0 (math.max 1 (+ 1 (math.floor (* (/ (. r :x) 1920) (- cols 1)))))
            x1 (math.max x0 (+ 1 (math.floor (* (/ (+ (. r :x) (. r :w)) 1920) (- cols 1)))))
            y0 (math.max 1 (+ 1 (math.floor (* (/ (. r :y) 900) (- rows 1)))))
            y1 (math.max y0 (+ 1 (math.floor (* (/ (+ (. r :y) (. r :h)) 900) (- rows 1)))))
            ch (label (. r :id))]
        (for [y y0 y1]
          (for [x x0 x1]
            (tset (. grid y) x ch)))))
    (table.concat (fcollect [_ y (ipairs grid)] (table.concat (. grid y))) "\n")))

;; ── 6. measure-text — glyph metrics without the browser ──────────
;; Deterministic metrics; the visualizer and layout lab use it
;; instead of measureText, so their math is testable headless.
(local mono-font {:char-w 7.2 :char-h 14 :size 11})

(fn measure-text [s font]
  (let [f (or font mono-font)
        n (string.len (tostring s))]
    {:w (* n (. f :char-w)) :h (. f :char-h) :chars n}))

{: grid-12 : solve-equalities : simplex
 : chrome-rects : rect-overlap? : no-overlaps? : rect-in-viewport?
 : render-ascii : measure-text : mono-font
 : canonicalize! : iterate!}
