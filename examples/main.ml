let demos =
  [
    ("gadt", Typed_expr.run);
    ("modules", Modules_demo.run);
    ("effects", Effects_demo.run);
    ("products", Products_demo.run);
    ("nullable", Nullable_demo.run);
    ("locality", Locality_demo.run);
    ("calc", Calc_demo.run);
  ]

let () =
  match Array.to_list Sys.argv with
  | [ _ ] ->
      List.iter
        (fun (name, run) ->
          Printf.printf "[%s]\n" name;
          run ())
        demos
  | [ _; "--list" ] -> List.iter (fun (name, _) -> print_endline name) demos
  | [ _; "calc"; source ] -> Calc_demo.print source
  | [ _; name ] when List.mem_assoc name demos -> (List.assoc name demos) ()
  | _ ->
      prerr_endline "Usage: just demo [--list | NAME | calc EXPRESSION]";
      exit 2
