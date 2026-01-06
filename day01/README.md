# Day 1

This is a Verilog and Hardcaml implementation of the Advent of Code 2025 - Day 1.

The Verilog implementation does not include any IO - the Hardcaml implementation does.

I first wrote the Verilog.  Then, after completing Day 2 in Hardcaml, I came back and used that code as a base to implement Day 1 in Hardcaml.  The Verilog helped me a lot when writing the Hardcaml - it is a fairly direct translation.

## Running

Running the test requires a test file following the Advent of Code format at
- `day01/verilog/day01.txt`  (for the Verilog)
- `day01/test/day01.txt`     (for the Hardcaml)

- the file must contain a list of movements, seperated by a newline
- Each 'movement' must be composed of the letter "L" or "R" followed by a 1, 2, or 3 digit number.

For the Verilog, you can build and run the test with:

```shell
$ cd day01/verilog
$ ./run_test.sh
```

For the Hardcaml, to run the test, synthesize, and place-and-route (no pin constraints, timing only):

```shell
$ cd day01
$ dune build
$ dune runtest
$ ./scripts/yosys_day01.sh
$ ./scripts/nextpnr_day01.sh
```

## Hardware Design (Hardcaml)

This design communicates over UART I/O, reading in a byte of ASCII text from the input file, and outputting byte values of ASCII text.  The testbench also sends one termination byte of '004' after the file to signal the end of the input file.

The pins are:

Input:
 - clock
 - clear
 - uart_rx_data : 8 bits
 - uart_rx_valid
 - uart_tx_ready

Output:
 - uart_tx_value : 8 bits
 - uart_tx_valid

The approach for this design was fairly standard, and ended up being almost exactly the same as my original Python implementation when doing the Advent of Code.  I opted to parse and encode the number as BCD so I wouldn't have to worry about taking the modulus.  The design only accepts numbers of length 3 or less, as that was the maximum length digit in my input file.

The main insight in the hardware implementation is that the moves mod 100 are bounded by 100, so to keep position between 0 and 99 you only ever have to add or subtract 100.  As stated, it is fairly straightforward.
