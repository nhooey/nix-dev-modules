(ns err)

(defn broken []
  (missing-symbol-fn 1 2))
