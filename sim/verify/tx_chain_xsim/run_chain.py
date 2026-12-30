import subprocess, sys, os
M = int(sys.argv[1]) if len(sys.argv)>1 else 9000
out = f"out_chain_{M}.txt"
s = open("tb_tx_chain_template.sv", encoding="utf-8").read()
s = s.replace("__MSG_LEN__", str(M)).replace("__OUTFILE__", out)
open("tb_tx_chain.sv", "w", encoding="utf-8").write(s)
env = os.environ.copy(); env["PATH"] = r"D:/software/xilinx/Vivado/2022.1/bin;" + env["PATH"]
def run(c):
    r = subprocess.run(c, shell=True, capture_output=True, text=True, env=env)
    if r.returncode: print((r.stdout+r.stderr)[-800:])
    return r.returncode
run("xvlog -sv -work work -d SIM_MOD tb_tx_chain.sv")
run("xelab work.tb_tx_chain -s tb_chain")
run(f"xsim --R tb_chain > sim_{M}.log 2>&1")
