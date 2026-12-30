import subprocess, sys, os
M = int(sys.argv[1]); BUFLEN = int(sys.argv[2]) if len(sys.argv)>2 else 32752
out=f"out_slow_{M}.txt"
s=open("tb_tx_chain_slow_template.sv",encoding="utf-8").read()
s=s.replace("__MSG_LEN__",str(M)).replace("__BUFLEN__",str(BUFLEN)).replace("out_chain_multi.txt",out)
open("tb_tx_chain_slow.sv","w",encoding="utf-8").write(s)
env=os.environ.copy(); env["PATH"]=r"D:/software/xilinx/Vivado/2022.1/bin;"+env["PATH"]
def run(c):
    r=subprocess.run(c,shell=True,capture_output=True,text=True,env=env)
    if r.returncode: print((r.stdout+r.stderr)[-1000:])
    return r.returncode
if run("xvlog -sv -work work -d SIM_MOD tb_tx_chain_slow.sv"): sys.exit(1)
if run("xelab work.tb_tx_chain_slow -s tb_slow"): sys.exit(1)
run(f"xsim --R tb_slow > sim_slow_{M}.log 2>&1")
