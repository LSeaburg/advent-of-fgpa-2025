import sys
from math import ceil, log
from sympy import mobius


# Should be straightforward to implement
# as static, since n (length) is known at compile time
def factors(n: int) -> list[int]:
    result = []
    for i in range(1, int(n**0.5) + 1):
        if n % i == 0:
            result.append(i)
            if i != n // i:
                result.append(n // i)
    return sorted(result[1:])


# Should be straightforward to implement
# as static, since length and partitions are known at compile time
def get_partition(length, partitions, i, val):
    part_size = length // partitions
    return (val // 10 ** (length - (i + 1) * part_size)) % 10 ** part_size


# These functions should keep lower and upper as BCD, 
# since you are only doing <, >, = comparisons
# and those are preserved with BCD
def calc_low(length, partitions, lower):
    fst = get_partition(length, partitions, 0, lower)
    for i in range(1, partitions):
        sec = get_partition(length, partitions, i, lower)
        if sec > fst:
            return fst + 1
        if sec < fst:
            return fst
    return fst


# These functions should keep lower and upper as BCD, 
# since you are only doing <, >, = comparisons
# and those are preserved with BCD
def calc_high(length, partitions, upper):
    fst = get_partition(length, partitions, 0, upper)
    for i in range(1, partitions):
        sec = get_partition(length, partitions, i, upper)
        if sec > fst:
            return fst
        if sec < fst:
            return fst - 1
    return fst


# Module that calculates the contribution of a given length and partitions
# to the total invalid IDs
# This module should be parameterized by length and partitions
# and should take in lower and upper as BCD (front padded with zeros)
# and should output the contributions for part one and part two as unsigned integers
#
# This should be parameterized from length MAX_LENGTH (say 16) down to length 1,
# and partitions only when they are divisible by length.  Also, don't need to 
# synthesize when the mobius function is 0, since that will be 0 for all contributions
def calc_contribution(length, partitions, lower, upper):
    # In hardware design, needs to be handled by leading zero check
    lower_len = ceil(log(lower, 10))
    upper_len = ceil(log(upper, 10))

    # Precomputed based on parameterized length and partitions
    partition_size = length // partitions

    # Need to be careful about leading zeros to determine length
    # If this module's length parameter is not within the range of the 
    # length of lower and the length of upper, module should output 0

    if length > lower_len:
        # Precomputed constant based on parameterized length and partitions
        low = 10 ** (partition_size - 1)
    else:
        low = calc_low(length, partitions, lower)

    if length < upper_len:
        # Precomputed constant based on parameterized length and partitions
        high = (10 ** partition_size) - 1
    else:
        high = calc_high(length, partitions, upper)

    # Convert from BCD to decimal, simple calculation
    summation = (high - low + 1) * (high + low) // 2

    # Precomputed based on parameterized length and partitions
    scale_factor = (10**length - 1) // (10**partition_size - 1)

    return summation * scale_factor


def invalid_ids(lower: int, upper: int, part_one=False) -> int:
    part_one = 0
    part_two = 0

    # Not needed in hardware design - all lengths are considered at the same time,
    # as they are each their own module
    lower_len = ceil(log(lower, 10))
    upper_len = ceil(log(upper, 10))

    # Seperate parameterized hardware modules for each length and partitions
    # Large area, but simple design
    # Then all these results are summed into two accumulators
    for length in range(lower_len, upper_len + 1):
        for partitions in factors(length):

            # Precomputed based on parameterized partitions
            sign = int(-mobius(partitions))
            contribution = calc_contribution(length, partitions, 
                                             lower, upper)

            # Two simple accumulators for part one and part two
            if partitions == 2:
                part_one += contribution
            
            part_two += sign * contribution

    return part_one, part_two


# Overall module should take in the following stream:
# Inputs:
#   clock
#   clear (1 bit)
#   lower (BCD, 64 bits)
#   upper (BCD, 64 bits)
#   in_valid (1 bit)
#   last (1 bit)
# Outputs:
#   part_one (64 unsigned bits)
#   part_two (64 unsigned bits)
#   out_valid (1 bit)
with open(sys.argv[1], "r") as file:
    ranges = file.readline().strip().split(",")

cleaned_ranges = []
for r in ranges:
    cleaned_ranges.append(tuple(map(int, r.split("-"))))

part_one_total = 0
part_two_total = 0

# Main module reads in two BCD inputs and sums them into two accumulators
# Waits for upper signal to output results
for cr in cleaned_ranges:
    new_p1, new_p2 = invalid_ids(*cr)
    part_one_total += new_p1
    part_two_total += new_p2

print(f"Part 1: {part_one_total}")
print(f"Part 2: {part_two_total}")
