import subprocess, sys, os
M = int(sys.argv[1]) if len(sys.argv)>1 else 70000
BUFLEN = int(sys.argv[2]) if len(sys.argv)>2 else 32752
out = f"out_multi_{M}.txt"
s = open("tb_tx_chain_multi_template.sv", encoding="utf-8").read()
s = s.replace("__MSG_LEN__", str(M)).replace("out_chain_multi.txt", out).replace("__BUFLEN__", str(BUFLEN))
open("tb_tx_chain_multi.sv", "w", encoding="utf-8").write(s)
env = os.environ.copy(); env["PATH"] = r"D:/software/xilinx/Vivado/2022.1/bin;" + env["PATH"]
def run(c):
    r = subprocess.run(c, shell=True, capture_output=True, text=True, env=env)
    if r.returncode: print((r.stdout+r.stderr)[-1200:])
    return r.returncode
rc = run("xvlog -sv -work work -d SIM_MOD tb_tx_chain_multi.sv")
if rc: sys.exit(1)
rc = run("xelab work.tb_tx_chain_multi -s tb_multi")
if rc: sys.exit(1)
run(f"xsim --R tb_multi > sim_multi_{M}.log 2>&1")
