open! Core
open! Hardcaml
open Signal

let digit_width = 4
let calc_width = 12
let acc_width = 16

module I = struct
  type 'a t = 
    { clock : 'a
    ; clear : 'a 
    ; valid : 'a
    ; last : 'a
    ; sign : 'a
    ; bcd0 : 'a[@ bits digit_width]
    ; bcd1 : 'a[@ bits digit_width]
    ; bcd2 : 'a[@ bits digit_width]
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

let create 
      scope 
      ({ clock; clear; valid; last; sign; bcd0; bcd1; bcd2;} : 
      _ I.t)
  : _ O.t
  =
  ignore scope;
  let spec = Reg_spec.create ~clock ~clear () in
  let const100 = of_unsigned_int ~width:calc_width 100 in
  let mul10 a = 
    Unsigned.((a @: zero 3) +: (a @: zero 1)) 
  in
  let open Always in
  (* Define registers *)
  let position =
    Variable.reg spec ~width:calc_width
      ~clear_to:(of_unsigned_int ~width:calc_width 50)
  in
  let part_one_count =
    Variable.reg spec ~width:acc_width ~clear_to:(zero acc_width)
  in
  let part_two_count =
    Variable.reg spec ~width:acc_width ~clear_to:(zero acc_width)
  in
  (* Define combinational logic *)
  let 
    move_temp = uextend ~width:calc_width (mul10 bcd1)
             +: uextend ~width:calc_width bcd0
  in
  let move = mux2 sign (zero calc_width -: move_temp) move_temp in
  let temp_pos = position.value +: move in 
  let wrap_left = Signed.(temp_pos <: zero calc_width) in
  let wrap_right = temp_pos >=: const100 in
  let pos_next = 
    mux2 wrap_left (temp_pos +: const100) 
    (mux2 wrap_right (temp_pos -: const100) temp_pos) 
  in
  let lands_on_zero = (pos_next ==: zero calc_width) &: (move <>: zero calc_width) in
  let wrap = (wrap_left |: wrap_right) &: (position.value <>: zero calc_width) in
  (* Define latches *)
  compile
    [ when_ valid
        [ position <-- pos_next
        ; part_one_count
          <-- part_one_count.value
              +: uextend ~width:acc_width lands_on_zero
        ; part_two_count
          <-- part_two_count.value
              +: uextend ~width:acc_width bcd2
              +: uextend ~width:acc_width (wrap |: lands_on_zero)
        ]
    ];
  let out_valid = last in
  { part_one = part_one_count.value; part_two = part_two_count.value; out_valid }
;;

let hierarchical scope =
  let module Scoped = Hierarchy.In_scope (I) (O) in
  Scoped.hierarchical ~here:[%here] ~scope create
;;

(* Provides UART IO to the core circuit*)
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
      | Reading_value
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
    let bcd0_reg = Variable.reg ~width:digit_width spec in
    let bcd1_reg = Variable.reg ~width:digit_width spec in
    let bcd2_reg = Variable.reg ~width:digit_width spec in
    let sign_reg = Variable.reg ~width:1 spec in
    let valid = Variable.wire ~default:gnd () in
    let last_reg = Variable.reg ~width:1 spec in
    let digit =
      uart_rx_data -: of_char '0'
      |> uresize ~width:digit_width
    in
    let is_digit =
      (uart_rx_data >=: of_char '0') &: (uart_rx_data <=: of_char '9')
    in
    let is_l = uart_rx_data ==: of_char 'L' in
    let is_r = uart_rx_data ==: of_char 'R' in
    let is_newline = uart_rx_data ==: of_char '\n' in
    let is_eof = uart_rx_data ==: of_char '\004' in
    (* State machine to read input and set valid signals. *)
    compile
      [ sm.switch
          [ ( Reading_value
            , [ when_ uart_rx_valid
                  [ when_ is_l [ sign_reg <--. 1 ]
                  ; when_ is_r [ sign_reg <--. 0 ]
                  ; when_ is_digit
                      [ bcd2_reg <-- bcd1_reg.value
                      ; bcd1_reg <-- bcd0_reg.value
                      ; bcd0_reg <-- digit 
                      ]
                  ; when_ is_newline 
                      [ valid <-- vdd
                      ; sign_reg <--. 0
                      ; bcd0_reg <--. 0
                      ; bcd1_reg <--. 0
                      ; bcd2_reg <--. 0
                      ]
                   ; when_ is_eof
                      [ last_reg <--. 1
                      ; sm.set_next States.Done]
                  ]
              ]
            )
          ; ( Done, [] )
          ]
      ];
    let core_in : _ Core_interface.I.t =
      { clock
      ; clear
      ; sign = sign_reg.value
      ; bcd0 = bcd0_reg.value
      ; bcd1 = bcd1_reg.value
      ; bcd2 = bcd2_reg.value
      ; valid = valid.value
      ; last = last_reg.value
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
