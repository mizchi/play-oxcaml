module Square_sum = Play_oxcaml_parallel.Square_sum

let check values =
  let expected =
    Iarray.fold_left
      (fun total value ->
        let value = Int64.of_int value in
        Int64.add total (Int64.mul value value))
      0L values
  in
  List.iter
    (fun kernel ->
      List.iter
        (fun domains ->
          let actual = Square_sum.sum ~kernel ~domains values in
          if actual <> expected then
            failwith
              (Printf.sprintf "Length %d, %d domains: expected %Ld, got %Ld"
                 (Iarray.length values) domains expected actual))
        [ 1; 2; 4 ])
    [ Square_sum.Boxed; Square_sum.Unboxed ]

let () =
  List.iter check
    [
      [::];
      [: -3 :];
      [: 1; 0; -5 :];
      [: min_int; max_int; 5; 9; -11 :];
      Iarray.init 100_009 (fun i -> (i mod 97) - 48);
    ];
  match Square_sum.sum ~kernel:Unboxed ~domains:0 [: 1 :] with
  | exception Invalid_argument _ -> ()
  | _ -> failwith "Expected a positive domain count"
