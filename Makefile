.RECIPEPREFIX := >
.PHONY: verify
verify:
>mkdir -p build results
>iverilog -g2012 -s test -o build/test rtl/tap.sv tb/test.sv
>vvp build/test > build/log
>python3 report.py
>test -s build/tap.vcd
>yosys -Q -q -p 'read_verilog -sv rtl/tap.sv; synth -top tap -noabc; check -assert; tee -o build/synth.json stat -json'
>python3 -c 'import json; print("TAP generic cells:",json.load(open("build/synth.json"))["design"]["num_cells"])'
