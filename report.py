"""Validate serial readbacks and determine a minimum diagnostic pattern set."""
import csv
from itertools import combinations
from pathlib import Path
from xml.etree import ElementTree

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from PIL import Image

names = ["Healthy", "Wire 0 SA0", "Wire 0 SA1", "Wire 1 SA0",
         "Wire 1 SA1", "Wired AND", "Swapped"]
reads = {}
edges = []
log = Path("build/log").read_text().splitlines()

for line in log:
    parts = line.split()
    if parts[:1] == ["READ"]:
        fault, pattern = map(int, parts[1:3])
        bits = [pattern & 1, pattern >> 1]
        if fault in (1, 2, 3, 4):
            bits[(fault-1)//2] = (fault-1) % 2
        elif fault == 5:
            bits = [min(bits)] * 2
        elif fault == 6:
            bits.reverse()

        actual = int(parts[3], 2)
        if actual != bits[0] + 2*bits[1] or (fault, pattern) in reads:
            raise ValueError(line)
        reads[fault, pattern] = actual

    if parts[:1] == ["EDGE"]:
        edges.append([int(parts[1])] + [int(v, 2) for v in parts[2:]])

expected_keys = {(f,p) for f in range(7) for p in range(4)}
if set(reads) != expected_keys or not edges or "PASS serial protocol" not in log:
    raise ValueError("Incomplete simulation")

out = Path("results")
out.mkdir(exist_ok=True)
with (out/"responses.csv").open("w", newline="") as stream:
    writer = csv.writer(stream, lineterminator="\n")
    writer.writerow(["case", "drive", "captured", "mismatch"])
    for (fault,pattern), value in sorted(reads.items()):
        writer.writerow([names[fault], format(pattern,"02b"),
                         format(value,"02b"), int(pattern != value)])

# Require every board model, including healthy, to have a unique response
# sequence. A single pass/fail bit would discard diagnostic information.
for size in range(1, 5):
    separating = []
    for patterns in combinations(range(4), size):
        responses = {tuple(reads[f,p] for p in patterns) for f in range(7)}
        if len(responses) == 7:
            separating.append(patterns)
    if separating:
        break

if separating != [(1,2)]:
    raise ValueError(f"Unexpected minimum diagnostic sets: {separating}")

print("PASS: 28 serial readbacks matched the board reference")
print("PASS: unique minimum diagnostic pair = 01, 10")
for f, name in enumerate(names):
    print(f"{name:12}  drive 01 -> {reads[f,1]:02b}    drive 10 -> {reads[f,2]:02b}")


def save(fig, name):
    fig.tight_layout()
    for ext in ("png", "svg"):
        path = out / f"{name}.{ext}"
        fig.savefig(path, dpi=160, metadata={"Date": None})
        if ext == "svg":
            lines = path.read_bytes().splitlines()
            path.write_bytes(b"\n".join(line.rstrip() for line in lines) + b"\n")
            ElementTree.parse(path)
        else:
            with Image.open(path) as image:
                image.verify()
    plt.close(fig)


plt.rcParams["svg.hashsalt"] = "boundary-scan"
fig, ax = plt.subplots(figsize=(7,4))
ax.imshow([[reads[f,p] != p for p in range(4)] for f in range(7)],
          cmap="Blues", vmin=0, vmax=1, aspect="auto")
for (fault,pattern), value in reads.items():
    ax.text(pattern, fault, format(value,"02b"), ha="center", va="center",
            color="white" if value != pattern else "black")
ax.set_xticks(range(4), ["00","01","10","11"])
ax.set_yticks(range(7), names)
ax.set(xlabel="Driven pattern",
       title="Serial readback per board model (dark = mismatch)")
save(fig, "responses")

fig, axes = plt.subplots(5,1,figsize=(9,5.5),sharex=True)
for col, (ax,label) in enumerate(zip(axes, ["TMS","TDI","TDO","Drive","Sense"]),1):
    ax.step(range(len(edges)), [r[col] for r in edges], where="post")
    ax.set_ylabel(label)
axes[-1].set_xlabel("TCK rising-edge sample, relative index")
fig.suptitle("Wired-AND bridge: applying 01 and scanning back 00")
save(fig, "bridge")
print("PASS: two PNGs and two SVGs generated and checked")
