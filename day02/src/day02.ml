open! Core
open! Hardcaml
open Signal

let max_digits = 16
let digit_width = 4
let bcd_width = max_digits * digit_width
let len_width = num_bits_to_represent (max_digits + 1)
let acc_width = 64

let pow10 n = Int.pow 10 n

type 'a valid_pipeline =
  { v0 : 'a
  ; v1 : 'a
  ; v2 : 'a
  ; v3 : 'a
  }
;;

module I = struct
  type 'a t =
    { clock : 'a
    ; clear : 'a
    ; lower : 'a [@bits bcd_width]
    ; upper : 'a [@bits bcd_width]
    ; valid : 'a
    ; last : 'a
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { part_one : 'a [@bits acc_width]
    ; part_two : 'a [@bits acc_width]
    ; out_valid : 'a
    }
  [@@deriving hardcaml]
end

module Core_interface = struct
  module I = I
  module O = O
end

(* Multiply by a constant using a bit-by-bit shift and add. *)
let mul_const ~width x const =
  let rec loop bit acc =
    if bit >= 63 || (1 lsl bit) > const
    then acc
    else (
      let acc =
        if const land (1 lsl bit) <> 0
        then acc +: uresize ~width (sll ~by:bit x)
        else acc
      in
      loop (bit + 1) acc)
  in
  loop 0 (zero width)

(* Compute the Mobius function. *)
let mobius n =
  let rec loop n p acc =
    if p * p > n
    then if n > 1 then acc * -1 else acc
    else if n % p <> 0
    then loop n (p + 1) acc
    else if n / p % p = 0
    then 0
    else loop (n / p) (p + 1) (acc * -1)
  in
  loop n 2 1
;;

(* Compute the factors of a number (excluding 1). *)
let calculate_factors n =
  let result = ref [] in
  let limit = Float.to_int (Float.sqrt (Float.of_int n)) in
  for i = 2 to limit do
    if n % i = 0 then result := i :: n / i :: !result
  done;
  List.concat [ [ n ]; !result ]
  |> List.dedup_and_sort ~compare:Int.compare
  |> List.filter ~f:(fun x -> x <> 1)
;;

(* Separate the BCD digits into a list of 4-bit values. *)
let digits_of_bcd x =
  List.init max_digits ~f:(fun idx ->
    let hi = bcd_width - (idx * digit_width) - 1 in
    let lo = hi - digit_width + 1 in
    select ~high:hi ~low:lo x)
;;

(* Determine number of BCD digits (not counting leading zeros). *)
let length_of_digits digits =
  let default_len = of_int_trunc ~width:len_width 1 in
  List.foldi digits ~init:default_len ~f:(fun idx acc digit ->
    let pos = of_int_trunc ~width:len_width (max_digits - idx) in
    let update = (digit <>:. 0) &: (pos >: acc) in
    mux2 update pos acc)
;;

(* Keep only the least-significant [length] digits. *)
let window_for_length digits length =
  List.drop digits (max_digits - length)
;;

(* Extract a partition as a concatenated BCD bus. *)
let partition_value digits ~part_size ~i =
  digits
  |> (fun d -> List.drop d (i * part_size))
  |> (fun d -> List.take d part_size)
  |> concat_msb
;;

(* Convert a concatenated BCD partition bus to binary. *)
let bcd_to_decimal ~part_size bcd_bus =
  let part_width = num_bits_to_represent (pow10 part_size) in
  let digit_width = 4 in
  let rec fold idx acc =
    if idx = part_size
    then acc
    else (
      let hi = (part_size - idx) * digit_width - 1 in
      let lo = hi - digit_width + 1 in
      let digit = select ~high:hi ~low:lo bcd_bus |> uresize ~width:part_width in
      let acc = uresize ~width:part_width acc in
      (* Multiply by 10 as (acc * 8) + (acc * 2) to avoid a generic multiplier. *)
      let acc_times_10 = uresize ~width:part_width ((sll ~by:3 acc) +: (sll ~by:1 acc)) in
      fold (idx + 1) (uresize ~width:part_width (acc_times_10 +: digit)))
  in
  fold 0 (zero part_width)
;;

let calc_low ~length ~partitions digits =
  let part_size = length / partitions in
  let part_width = num_bits_to_represent (pow10 part_size) in
  let first = partition_value digits ~part_size ~i:0 in
  let first_decimal = bcd_to_decimal ~part_size first in
  let fst_plus_one = uresize ~width:part_width (first_decimal +:. 1) in
  let rec loop idx (res, decided) =
    if idx = partitions
    then res
    else (
      let sec = partition_value digits ~part_size ~i:idx in
      let gt = sec >: first in
      let lt = sec <: first in
      let new_res = mux2 decided res (mux2 gt fst_plus_one (mux2 lt first_decimal res)) in
      let new_decided = decided |: gt |: lt in
      loop (idx + 1) (new_res, new_decided))
  in
  loop 1 (first_decimal, gnd)
;;

let calc_high ~length ~partitions digits =
  let part_size = length / partitions in
  let part_width = num_bits_to_represent (pow10 part_size) in
  let first = partition_value digits ~part_size ~i:0 in
  let first_decimal = bcd_to_decimal ~part_size first in
  let fst_minus_one = uresize ~width:part_width (first_decimal -:. 1) in
  let rec loop idx (res, decided) =
    if idx = partitions
    then res
    else (
      let sec = partition_value digits ~part_size ~i:idx in
      let gt = sec >: first in
      let lt = sec <: first in
      let new_res = mux2 decided res (mux2 gt first_decimal (mux2 lt fst_minus_one res)) in
      let new_decided = decided |: gt |: lt in
      loop (idx + 1) (new_res, new_decided))
  in
  loop 1 (first_decimal, gnd)
;;

let calc_contribution
    ~spec
    ~valids
    ~length
    ~partitions
    ~lower_digits
    ~upper_digits
    ~lower_len
    ~upper_len
  =
  let part_size = length / partitions in
  let part_width = num_bits_to_represent (pow10 part_size) in
  let len_const = of_int_trunc ~width:len_width length in
  let low_const = of_int_trunc ~width:part_width (pow10 (part_size - 1)) in
  let high_const = of_int_trunc ~width:part_width (pow10 part_size - 1) in
  let low =
    mux2
      (lower_len <: len_const)
      low_const
      (calc_low ~length ~partitions lower_digits)
  in
  let high =
    mux2
      (len_const <: upper_len)
      high_const
      (calc_high ~length ~partitions upper_digits)
  in
  let in_range = (lower_len <=: len_const) &: (upper_len >=: len_const) in
  (* Perform calculation two bits wider to avoid overflow. *)
  let calculation_width = part_width + 2 in
  let low = uresize ~width:calculation_width low in
  let high = uresize ~width:calculation_width high in
  let range_count = (high -: low) +:. 1 in
  let range_sum = high +: low in
  (* Pipeline the summation to shorten the critical path. *)
  let in_range_r1 = reg spec ~enable:valids.v0 in_range in
  let in_range_r2 = reg spec ~enable:valids.v1 in_range_r1 in
  let in_range_r3 = reg spec ~enable:valids.v2 in_range_r2 in
  (* First stage of the pipeline performs all calculations to find range_count and range_sum. *)
  let range_count_r = reg spec ~enable:valids.v0 range_count in
  let range_sum_r = reg spec ~enable:valids.v0 range_sum in
  (* Second stage of the pipeline multiplies range_count and range_sum. *)
  let product = range_count_r *: range_sum_r in
  let product_r = reg spec ~enable:valids.v1 product in
  (* Third stage of the pipeline resizes and multiplies by the scale factor. *)
  let summation = srl ~by:1 product_r in
  let summation_acc = uresize ~width:acc_width summation in
  let scale_factor = (pow10 length - 1) / (pow10 part_size - 1) in
  let contribution =
    mul_const ~width:acc_width summation_acc scale_factor |> uresize ~width:acc_width
  in
  let contribution_r = reg spec ~enable:valids.v2 contribution in
  mux2 in_range_r3 contribution_r (zero acc_width)
;;

(* Nested folds to create parameterized modules for each length and partition size. *)
let calc_all spec valids lower_digits upper_digits lower_len upper_len =
  let p1_terms, p2_terms =
    List.fold
      (List.init max_digits ~f:(fun idx -> idx + 1))
      ~init:([], [])
      ~f:(fun (p1s, p2s) length ->
        let factors = calculate_factors length in
        let lower_window = window_for_length lower_digits length in
        let upper_window = window_for_length upper_digits length in
        List.fold factors ~init:(p1s, p2s) ~f:(fun (p1s, p2s) partitions ->
          let contribution =
            calc_contribution
              ~spec
              ~valids
              ~length
              ~partitions
              ~lower_digits:lower_window
              ~upper_digits:upper_window
              ~lower_len
              ~upper_len
          in
          let p1s = if partitions = 2 then contribution :: p1s else p1s in
          let p2s =
            match -mobius partitions with
            | 1 -> contribution :: p2s
            | -1 -> ((zero acc_width) -: contribution) :: p2s
            | 0 -> p2s
            | _ -> failwith "unexpected mobius sign"
          in
          p1s, p2s))
  in
  let sum_tree signals =
    match signals with
    | [] -> zero acc_width
    | _ -> List.reduce_balanced_exn signals ~f:(+:)
  in
  sum_tree p1_terms, sum_tree p2_terms
;;

let create scope ({ clock; clear; lower; upper; valid; last } : _ I.t)
  : _ O.t
  =
  ignore scope;
  let spec = Reg_spec.create ~clock ~clear () in
  let valids =
    let v0 = valid in
    let v1 = reg spec v0 in
    let v2 = reg spec v1 in
    let v3 = reg spec v2 in
    { v0; v1; v2; v3 }
  in
  let lower_digits = digits_of_bcd lower in
  let upper_digits = digits_of_bcd upper in
  let lower_len = length_of_digits lower_digits in
  let upper_len = length_of_digits upper_digits in
  let part_one_inc, part_two_inc =
    calc_all spec valids lower_digits upper_digits lower_len upper_len
  in
  (* Accumulators for final results. *)
  let part_one =
    reg_fb spec ~width:acc_width ~f:(fun acc ->
      mux2 valids.v3 (acc +: part_one_inc) acc)
  in
  let part_two =
    reg_fb spec ~width:acc_width ~f:(fun acc ->
      mux2 valids.v3 (acc +: part_two_inc) acc)
  in
  (* Delay last signal to align with final input. *)
  let last_d1 = reg spec ~enable:valid last in
  let last_d2 = reg spec last_d1 in
  let last_d3 = reg spec last_d2 in
  let out_valid = reg spec (valids.v3 &: last_d3) in
  { part_one; part_two; out_valid }
;;

let hierarchical scope =
  let module Scoped = Hierarchy.In_scope (I) (O) in
  Scoped.hierarchical ~here:[%here] ~scope create
;;

(* UART-fronted top that parses ASCII ranges and emits results over UART using
   [Print_decimal_outputs]. *)
module Uart_io = struct
  module I = struct
    type 'a t =
      { clock : 'a
      ; clear : 'a
      ; uart_rx_data : 'a [@bits 8]
      ; uart_rx_valid : 'a
      ; uart_tx_ready : 'a
      }
    [@@deriving hardcaml]
  end

  module O = struct
    type 'a t =
      { uart_tx_value : 'a [@bits 8]
      ; uart_tx_valid : 'a
      }
    [@@deriving hardcaml]
  end

  module States = struct
    type t =
      | Reading_lower
      | Reading_upper
      | Done
    [@@deriving sexp_of, compare ~localize, equal, enumerate, variants]
  end

  let create 
        scope 
        ({ clock
          ; clear
          ; uart_rx_data
          ; uart_rx_valid
          ; uart_tx_ready
         } : 
          _ I.t)
    : _ O.t
    =
    let spec = Reg_spec.create ~clock ~clear () in
    let open Always in
    let sm = State_machine.create (module States) spec in
    let lower_reg = Variable.reg ~width:bcd_width spec in
    let upper_reg = Variable.reg ~width:bcd_width spec in
    let valid = Variable.wire ~default:gnd () in
    let last = Variable.wire ~default:gnd () in
    let digit =
      uart_rx_data -: of_char '0'
      |> uresize ~width:digit_width
    in
    let is_digit =
      (uart_rx_data >=: of_char '0') &: (uart_rx_data <=: of_char '9')
    in
    let is_dash = uart_rx_data ==: of_char '-' in
    let is_comma = uart_rx_data ==: of_char ',' in
    let is_newline = uart_rx_data ==: of_char '\n' in
    (* State machine to read input and set valid signals. *)
    compile
      [ sm.switch
          [ ( Reading_lower
            , [ when_ uart_rx_valid
                  [ when_ is_digit
                      [ lower_reg <-- (sll ~by:4 lower_reg.value) +: uresize ~width:bcd_width digit ]
                  ; when_ is_dash [ sm.set_next States.Reading_upper ]
                  ]
              ]
            )
          ; ( Reading_upper
            , [ when_ uart_rx_valid
                  [ when_ is_digit
                      [ upper_reg <-- (sll ~by:4 upper_reg.value) +: uresize ~width:bcd_width digit ]
                  ; when_ (is_comma |: is_newline)
                      [ valid <-- vdd
                      ; last <-- is_newline
                      ; lower_reg <--. 0
                      ; upper_reg <--. 0
                      ]
                  ; when_ is_comma
                      [ sm.set_next States.Reading_lower ]
                  ; when_ is_newline
                      [ sm.set_next States.Done ]
                  ]
              ]
            )
          ; ( Done, [] )
          ]
      ];
    let core_in : _ Core_interface.I.t =
      { clock
      ; clear
      ; lower = lower_reg.value
      ; upper = upper_reg.value
      ; valid = valid.value
      ; last = last.value
      }
    in
    let core = hierarchical scope core_in in
    let printer_in : _ Print_decimal_outputs.I.t =
      { clock
      ; clear
      ; part1 = core.part_one
      ; part2 = core.part_two
      ; done_ = core.out_valid
      ; uart_tx_ready
      }
    in
    let printer = Print_decimal_outputs.hierarchical scope printer_in in
    { uart_tx_value = printer.uart_tx.value; uart_tx_valid = printer.uart_tx.valid }
  ;;

  let hierarchical scope =
    let module Scoped = Hierarchy.In_scope (I) (O) in
    Scoped.hierarchical ~here:[%here] ~scope create
  ;;
end
