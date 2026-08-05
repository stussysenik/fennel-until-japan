;; vdom.fnl — the view is a pure function, the diff is data
;;
;; The deck never touches the DOM. Every frame it computes the new
;; vdom (a plain table), diffs it against the previous one, and hands
;; the host a list of patch operations. The host (JS in the browser,
;; fake in tests) is the only thing that mutates the real DOM.
;;
;;   h("div", {:attrs {:class "flex"} :on {:click "nav/go"}}, [...])
;;
;; to-string projects a vdom into an HTML string — the golden test
;; asserts on that projection, so the browser markup is proven before
;; a browser ever opens.

;; ── construction ────────────────────────────────────────────────
(fn h [tag props ...]
  (local args [...] )
  (let [kids (if (or (= (length args) 0)
                     (and (= (length args) 1)
                          (or (= (type (. args 1)) :table)
                              (= (. args 1) nil))))
                 (or (. args 1) [])
                 args)]
    {:tag tag :props (or props {}) :children kids}))

(fn text? [n]
  (or (= (type n) :string) (= (type n) :number)))

(fn normalize [children]
  (icollect [_ c (ipairs children)]
    (if (text? c)
        {:tag :text :text (tostring c)}
        c)))

;; ── html projection (golden tests) ──────────────────────────────
(fn esc [s]
  (-> s
      (string.gsub "&" "&amp;")
      (string.gsub "<" "&lt;")
      (string.gsub ">" "&gt;")
      (string.gsub "\"" "&quot;")))

(fn attrs->string [attrs]
  (let [parts []]
    (each [k v (pairs (or attrs {}))]
      (when (and (not= k :style) (not= k :on))
        (table.insert parts (.. (tostring k) "=\"" (esc (tostring v)) "\""))))
    (let [style (and attrs (. attrs :style))]
      (when (and style (> (length style) 0))
        (table.insert parts (.. "style=\"" (esc style) "\""))))
    (if (> (length parts) 0)
        (.. " " (table.concat parts " "))
        "")))

(fn to-string [vnode]
  (if (text? vnode)
      (esc (tostring vnode))
      (if (= (. vnode :tag) :text)
          (esc (. vnode :text))
          (let [tag (. vnode :tag)
                attrs (attrs->string (. vnode :props :attrs))
                kids (icollect [_ c (ipairs (. vnode :children))]
                       (to-string c))]
            (.. "<" tag attrs ">"
                (table.concat kids)
                "</" tag ">")))))

;; ── diffing — the render is the diff ────────────────────────────
;; patch ops:
;;   {:op :set-attrs :path [..] :attrs {k v}}      merge attrs
;;   {:op :set-style :path [..] :style "css"}      replace style string
;;   {:op :set-text  :path [..] :text s}           set text content
;;   {:op :insert   :path [..] :index i :node n}   insert child
;;   {:op :remove   :path [..] :index i}           remove child
;;   {:op :replace  :path [..] :node n}            swap node (tag change)
;; path = array of child indices from the root.
(fn attrs-diff [a b]
  (local out {})
  (each [k v (pairs (or b {}))]
    (when (not= (. (or a {}) k) v)
      (tset out k v)))
  (if (= (next out) nil) nil out))

(fn same-node? [a b]
  (and (= (. a :tag) (. b :tag))
       (or (not (. a :key)) (= (. a :key) (. b :key)))))

(fn match-index [children i target]
  ;; find the child in `children` matching target's key, else fall
  ;; back to positional index
  (if (and (. target :key) children)
      (let [idx (icollect [j c (ipairs children)] (when (= (. c :key) (. target :key)) j))]
        (if (> (length idx) 0) (. idx 1) i))
      i))

(fn diff [prev next]
  ;; prev/next are vnode trees; returns list of patch ops
  (local ops [])
  (local path [])
  (fn walk [a b]
    (if (and (text? a) (text? b))
        (when (not= (tostring a) (tostring b))
          (table.insert ops {:op :set-text :path (icollect [_ v (ipairs path)] v)
                             :text (tostring b)}))
        (or (text? a) (text? b))
        (table.insert ops {:op :replace :path (icollect [_ v (ipairs path)] v) :node b})
        (if (not= (. a :tag) (. b :tag))
            (table.insert ops {:op :replace :path (icollect [_ v (ipairs path)] v) :node b})
            (do
              (let [ad (. a :props :attrs)
                    bd (. b :props :attrs)
                    d (attrs-diff ad bd)]
                (when d
                  (table.insert ops {:op :set-attrs :path (icollect [_ v (ipairs path)] v)
                                     :attrs d})))
              (let [as (and (. a :props) (. a :props :style))
                    bs (and (. b :props) (. b :props :style))]
                (when (not= (or as "") (or bs ""))
                  (table.insert ops {:op :set-style :path (icollect [_ v (ipairs path)] v)
                                     :style (or bs "")})))
              (let [ca (or (. a :children) [])
                    cb (or (. b :children) [])
                    n (math.max (length ca) (length cb))]
                (for [i 1 n]
                  (let [pa (. ca i)
                        pb (. cb i)]
                    (table.insert path i)
                    (if (and (not pa) pb)
                        (table.insert ops {:op :insert :path (icollect [_ v (ipairs path)] v)
                                           :index i :node pb})
                        (and pa (not pb))
                        (table.insert ops {:op :remove :path (icollect [_ v (ipairs path)] v)
                                           :index i})
                        (and pa pb)
                        (do
                          (let [ai (match-index ca i pb)]
                            (if (and (not= ai i) (. ca ai) pb)
                                (table.insert ops {:op :insert :path (icollect [_ v (ipairs path)] v)
                                                   :index i :node pb})
                                (walk (. ca ai) pb))))
                        nil)
                    (table.remove path (length path)))))))))
  (walk prev next)
  ops)

{: h : text? : normalize : to-string : attrs->string
 : diff : same-node?}
