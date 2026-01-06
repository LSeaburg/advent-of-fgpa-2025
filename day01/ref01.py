import sys
from math import fmod

# Convert each line to an integer
def process_line(line):
    line = line.strip()
    val = int(line[1:])
    if line[0] == "L":
        return -val
    return val

with open(sys.argv[1], "r") as file:
    text = file.readlines()
    
moves = [process_line(line) for line in text]

pos = 50
part_one_count = 0
part_two_count = 0

for move in moves:

    part_two_count += abs(move) // 100
    move = int(fmod(move, 100))

    if pos != 0 and (pos + move) not in range(101):
        part_two_count += 1

    pos = (pos + move) % 100
    if pos == 0 and move != 0:
        part_one_count += 1
        part_two_count += 1

print(f"Part 1: {part_one_count}")
print(f"Part 2: {part_two_count}")
