;; db.fnl — the initial state, ported verbatim from the ClojureScript
;; original (untiljapan-remake/src/untiljapan/db.cljs). The db is a
;; plain immutable table; every transition produces a new one.

(local slides
       [{:id :hero}
        {:id :music}
        {:id :newsletter}
        {:id :visualizer}])

(local default-db
       {:active-slide :hero
        :slides slides
        :theme :dark
        :color-mode :mono ; :mono (silent luxury) or :chroma (psychedelic clean)
        :remix? false
        :newsletter {:status :idle
                     :email ""}
        :audio {:playing? false
                :volume 0.6}
        :transition {:status :idle ; :idle, :switching, :resolving
                     :from nil
                     :to nil}
        :pitch-panel {:visible? false ; the review rail lives outside the page
                      :animations? true
                      :grid-lines? true
                      :hero? true
                      :music? true
                      :newsletter? true
                      :visualizer? true}})

{: slides : default-db}
