import subprocess, sys, os
M = int(sys.argv[1]) if len(sys.argv)>1 else 40000
BUFLEN = int(sys.argv[2]) if len(sys.argv)>2 else 32752
out = f"out_conc_{M}.txt"
s = open("tb_tx_chain_conc_template.sv", encoding="utf-8").read()
s = s.replace("__MSG_LEN__", str(M)).replace("out_chain_multi.txt", out).replace("__BUFLEN__", str(BUFLEN))
open("tb_tx_chain_conc.sv", "w", encoding="utf-8").write(s)
env = os.environ.copy(); env["PATH"] = r"D:/software/xilinx/Vivado/2022.1/bin;" + env["PATH"]
def run(c):
    r = subprocess.run(c, shell=True, capture_output=True, text=True, env=env)
    if r.returncode: print((r.stdout+r.stderr)[-1500:])
    return r.returncode
run("xvlog -sv -work work -d SIM_MOD tb_tx_chain_conc.sv")
run("xelab work.tb_tx_chain_multi -s tb_conc")
run(f"xsim --R tb_conc > sim_conc_{M}.log 2>&1")
