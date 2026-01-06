open! Core
open! Hardcaml
open! Stdio
open Expect_test_helpers_core

module Uart_sim = Cyclesim.With_interface (Day01.Uart_io.I) (Day01.Uart_io.O)

(* Sends input text to UART wrapper one byte at a time. *)
let drive_uart_wrapper input_text =
  let scope = Scope.create ~flatten_design:true () in
  let sim = Uart_sim.create (Day01.Uart_io.hierarchical scope) in
  let inputs : _ Day01.Uart_io.I.t = Cyclesim.inputs sim in
  let outputs : _ Day01.Uart_io.O.t = Cyclesim.outputs sim in
  let cycle () = Cyclesim.cycle sim in
  let send_char c =
    inputs.uart_rx_data := Bits.of_int_trunc ~width:8 (Char.to_int c);
    inputs.uart_rx_valid := Bits.vdd;
    cycle ();
    inputs.uart_rx_valid := Bits.gnd;
    cycle ()
  in
  inputs.clear := Bits.vdd;
  inputs.uart_tx_ready := Bits.vdd;
  inputs.uart_rx_valid := Bits.gnd;
  inputs.uart_rx_data := Bits.zero 8;
  cycle ();
  inputs.clear := Bits.gnd;
  String.iter input_text ~f:send_char;
  send_char '\004';
  (* Collect output text from UART wrapper into Buffer. *)
  let buffer = Buffer.create 256 in
  let rec collect remaining_cycles =
    if remaining_cycles = 0
    then ()
    else (
      if Bits.to_bool !(outputs.uart_tx_valid)
      then (
        let ch = Bits.to_int_trunc !(outputs.uart_tx_value) |> Char.of_int_exn in
        Buffer.add_char buffer ch;
        if Char.equal ch '\004'
        then ()
        else (
          cycle ();
          collect (remaining_cycles - 1)))
      else (
        cycle ();
        collect (remaining_cycles - 1)))
  in
  (* Allow plenty of cycles for decimal conversion and transmission. *)
  collect 100;
  Buffer.contents buffer
;;

let%expect_test "uart wrapper produces expected output" =
  let filename = "day01.txt" in
  let input_text =
    let raw = In_channel.read_all filename in
    if String.is_suffix raw ~suffix:"\n" then raw else raw ^ "\n"
  in
  let uart_output = drive_uart_wrapper input_text in
  print_endline uart_output;
  [%expect
    {|
    Part 1: 1084
    Part 2: 6475
    
    |}]
;;
