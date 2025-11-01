
all: sim clean

# This compiles with VCS and runs simulation
compile_and_sim:
	${VCS_HOME}/bin/vcs -R -full64 -sverilog asu_addv_syncfifo.sv asu_addv_syncfifo_tb.sv -debug_access+all |& tee compile_and_sim.log

# This compiles with VCS
compile:
	${VCS_HOME}/bin/vcs -full64 -sverilog asu_addv_syncfifo.sv asu_addv_syncfifo_tb.sv -debug_access+all |& tee compile.log

# This compiles with VCS and also generates the database for Verdi
compile_verdi_mult:
	${VCS_HOME}/bin/vcs -full64 -sverilog tb_fp32_mult.sv fp_mult_1cycle_edited.sv -debug_access+all -kdb -lca  |& tee compile_verdi.log

compile_verdi_mult_fp8:
	${VCS_HOME}/bin/vcs -full64 -sverilog tb_fp8mult.sv fp_mult_1cycle_edited_to_fp8.sv -debug_access+all -kdb -lca  |& tee compile_verdi.log

compile_verdi_matmul:
	${VCS_HOME}/bin/vcs -full64 -sverilog matmul_with_ram_tb.v matmul_with_ram.v apb_slave.v matmul.v fp_mult_1cycle_edited_to_fp8.sv fp_addsub_1cycle.sv -debug_access+all -kdb -lca  |& tee compile_verdi.log

compile_verdi_addsub:
	${VCS_HOME}/bin/vcs -full64 -sverilog tb_fpaddsub.sv fp_addsub_1cycle.sv -debug_access+all -kdb -lca  |& tee compile_verdi.log

compile_verdi_addsub_1cycle:
	${VCS_HOME}/bin/vcs -full64 -sverilog tb_fp8addsub.sv fp_addsub_1cycle.sv -debug_access+all -kdb -lca  |& tee compile_verdi.log

#This compiles UVM as well, but we are not using it for now
compile_uvm:
	${VCS_HOME}/bin/vcs -full64 -sverilog asu_addv_syncfifo.sv asu_addv_syncfifo_tb.sv -debug_access+all -ntb_opts uvm |& tee compile_uvm.log


# This runs simulation
sim:
	./simv

# This launches Verdi
waves_verdi:
	$(VERDI_HOME)/bin/verdi -dbdir ./simv.daidir -ssf novas.fsdb -nologo

clean:
	\rm -rf *.log *.h  csrc DVEFiles simv.daidir simv ucli.key vcdplus.vpd *.syn *.pvl *.mr *.svf command.log *.txt novas.conf  novas.rc  verdi_config_file  verdiLog novas.fsdb novas.log novas_dump.log

