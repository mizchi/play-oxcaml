open Base

type profile = { target : string; extensions : string list } [@@deriving sexp]

let sample () =
  let profile =
    {
      target = "native";
      extensions =
        List.dedup_and_sort
          [ "modes"; "layouts"; "modes" ]
          ~compare:String.compare;
    }
  in
  profile |> sexp_of_profile |> profile_of_sexp |> sexp_of_profile
  |> Stdio.print_s

let%expect_test "round-trip a typed build profile" =
  sample ();
  [%expect {| ((target native) (extensions (layouts modes))) |}]
