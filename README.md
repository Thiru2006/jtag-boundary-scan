# JTAG boundary scan for board interconnect testing

A 16-state test access port drives two output pins and captures two input
pins across a simulated board connection. A serial host applies all four
input patterns and reads each captured word back through TDO.

## Instructions and timing

| Opcode | Instruction | Behavior |
|---|---|---|
| 00 | EXTEST | Drive the preloaded output latch and capture board pins |
| 01 | SAMPLE/PRELOAD | Preserve functional pin control, sample pins and preload the test latch |
| 11 | BYPASS | Shift through one bit |
| 10 | Reserved | Select the bypass path |

The instruction register captures 01. The four-bit boundary register
captures `{pin_in, pin_out}` and shifts least-significant bit first.
TMS and TDI are sampled on rising TCK. TDO and update latches change on
falling TCK. Active-low asynchronous reset or the TMS reset sequence
selects BYPASS. This instructional implementation uses an always-driven
TDO and a two-wire digital board model.

## Experiment

The seven board conditions are healthy, each wire stuck at either
polarity, a wired-AND bridge, and a wire swap. Each simulated board has
at most one fault. The Python checker validates 28 serial readbacks
and searches subsets of the four legal drive patterns. A diagnostic set
must give a different response sequence for every board condition.

![Serial responses for each board condition](results/responses.svg)

Only the pair 01 and 10 distinguishes all seven conditions using two
patterns. Equal-valued patterns cannot expose a wire swap. Under the
wired-AND model, both opposite-valued patterns are observed as 00.

![Bridge experiment sampled on TCK rising edges](results/bridge.svg)

## Reproduce

Run `make verify` with GNU Make, Icarus Verilog, Python 3, Matplotlib
and Yosys. The simulator also checks instruction capture, one-bit bypass
delay, preload handoff, pause/resume during instruction and data scans,
and return to functional pin control after TMS reset.

- [All serial readbacks](results/responses.csv)
- Waveform for GTKWave: `build/tap.vcd`
- Generic synthesis report for the TAP alone: `build/synth.json`
