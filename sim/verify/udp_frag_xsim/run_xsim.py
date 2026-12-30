import subprocess, sys, os

M = int(sys.argv[1]) if len(sys.argv) > 1 else 32700
out = f"out{M}.txt"
s = open("tb_udp_tx_ctrl_template.sv", encoding="utf-8").read()
s = s.replace("__MSG_LEN__", str(M)).replace("__OUTFILE__", out)
open("tb_udp_tx_ctrl.sv", "w", encoding="utf-8").write(s)

env = os.environ.copy()
env["PATH"] = r"D:/software/xilinx/Vivado/2022.1/bin;" + env["PATH"]

def run(cmd, logfile=None):
    r = subprocess.run(cmd, shell=True, capture_output=True, text=True, env=env)
    txt = (r.stdout or "") + (r.stderr or "")
    if logfile:
        open(logfile, "w", encoding="utf-8", errors="ignore").write(txt)
    print(f"--- {cmd} rc={r.returncode}")
    print(txt[-600:])
    return r

run("xvlog -sv -work work tb_udp_tx_ctrl.sv")
run("xelab work.tb_udp_tx_ctrl -s tb_sim")
run("xsim --R tb_sim", logfile=f"sim{M}.log")
