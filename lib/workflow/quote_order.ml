open Play_oxcaml_domain

let run lines = Result.bind (Order.validate lines) Order.price
