# Day 2

This is a Hardcaml implementation of Advent of Code 2025 - Day 2.

Disclaimer: While I generated the ideas of how I wanted the hardware to behave, I relied on AI tools to help me express, implement, and debug this design in Hardcaml.  I will leave it's validity to judge's discretion.

## Running

Running the test requires a test file following the Advent of Code format at  
- `day02/test/day02.txt`

- the file must contain a list of ranges, each seperated by a comma ','
- Each range must consist of two integers, seperated by a dash '-'
- Each integer must by 16 digits or less

To build, run tests, synthisize, and run basic timing:

```shell
$ cd day02
$ dune build
$ dune runtest
$ ./scripts/yosys_day02.sh
$ ./scripts/nextpnr_day02.sh
```

## Algorithm Design

The Advent of Code 2025 - Day 2 requires you to sum 'invalid' IDs over a list of ranges, where an 'invalid ID' is defined as one that can be written as a repeating list of numbers.  The intuitive approach is to loop over the numbers in the range, check if each number can be considered an 'invalid ID', and accumulate them.

There is, however, a more efficient approach.  Consider partitioning a number of length *l* into *p* partitions - note that *p* divides *l*.

An invalid ID occurs when all partition values are the same.  We can see that, in a range, invalid IDs with the same *l* and *p* will have base partition values that increment by 1. For example, consider the range 123123123-456456456:

First, we can write 123123123 as 123 * 1001001.  The next invalid ID after this will be 

124 * 1001001 = 124124124, then
125 * 1001001 = 125125125

So we can write the invalid IDs as 

(SUM from 123 to 456) * 1001001

which can be directly computed as a closed expression.

In general we loop over all of the lengths of values that the range covers, and for each length, loop over every factor to find number of partitions that can be made.  For each of these combinations we can find the first valid partition value, find the last valid partition value, and then directly calculate the contribution.

We do have to be careful of double-counting.  For example, an invalid ID found by dividing a number into 4 partitions will completely overlap those found by dividing the number into 2 partitions:

```
12 12 12 12    # Four partitions    (zero out contribution)
1212   1212    # Two partitions
```

Likewise, consider a number of length 10.  Dividing into 2, 5 and 10 positions will all count the following number:

```
2 2 2 2 2 2 2 2 2 2    # Ten partitions     (negate to counter contribution from 5)
22  22  22  22  22     # Five partitions
22222         22222    # Two partitions
```

Working through these, it becomes clear that we can multiply each contribution by the negative of the [mobius function](https://en.wikipedia.org/wiki/Möbius_function) of the numnber of partitions to account for this.  In brief, this is because square numbers will overlap, and numbers with even prime parity needs to cancel the excess contributions.

See the reference Python file for details about the calculation.  The comments about hardware considerations helped me implement this in Hardcaml.

## Hardware Design

This design communicates over UART I/O, reading in a byte of ASCII text from the input file, and outputting byte values of ASCII text.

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

Taking this approach involves a loop over (*length*, *partition*) tuples.  However, instead of looping through the values over time, I decided to try to take advantage of Hardcaml's hardware generation features.  While it takes far more space, we can generate circuitry to calculate the contribution from all (*l*, *p*) tuples at the same time and accumulate the outputs.

Most of the constants, including the values of the mobius function, can be computed at compile-time, meaning they don't require any hardware for calculation.  Additionally, most of the mutiplications are by such constants, allowing us to use shifts and adds to save on the number of DSPs used on the FPGA.
