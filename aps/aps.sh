#! /bin/bash

#----------------------------------------------------
#  aps.sh : AGT PSDM & TOMO SCRIPT
#  author : HOUSIAN
# version : 20260428, support qiso-psdm
#         : 20260204, new style
#         : 20260119, support rtm
#         : 20260107, support qtti-psdm
#         : 20251225, support tomo
#         : 20251218, refactor code, support tti
#         : 20251217, first version
#----------------------------------------------------


func_modify_val() {
	local PROJ_FILE="$1"
	local value_name="$2"

	old=$(grep "^${value_name}=" "$PROJ_FILE" | cut -d= -f2)

	echo ""
	echo "Current ${value_name}: $old"

	echo " "
	default="y"
	read -p "Do you want to continue to modify ${value_name}=$old? (y/n) [default: $default]: " yn
	yn=${yn:-$default}
	if [[ "$yn" != "n" ]]; then
		echo " "
		read -p "Enter new ${value_name} [default: $old]: " new
		new=${new:-$old}
		sed -i "s|^${value_name}=.*|${value_name}=$new|" "$PROJ_FILE"
	fi
}

func_gen_segyread(){
	rm p01_segy2ns.sh

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	data=$(grep "^data=" "$PROJ_FILE" | cut -d= -f2)
	datadir=$(grep "^datadir=" "$PROJ_FILE" | cut -d= -f2)
	offsetinterval=$(grep "^offsetinterval=" "$PROJ_FILE" | cut -d= -f2)

	echo "#!/bin/bash" >> p01_segy2ns.sh
	echo " " >> p01_segy2ns.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p01_segy2ns.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segy2ns tape=${data} key=OFFSET,IL,XL map=37l,17l,21l outdir=$datadir" >> p01_segy2ns.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssethw indir=$datadir key=OFFSETregu expression=\"rint(sqrt((SOU_X-REC_X)^2+(SOU_Y-REC_Y)^2)/${offsetinterval})*${offsetinterval}\"" >> p01_segy2ns.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssort indir=$datadir index=OFFSETregu,IL,XL tolerance=0 tmpfile=$projdir/tmp.bin outdir=$datadir/sortoffset" >> p01_segy2ns.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssethw indir=$datadir/sortoffset key=OFFSET expression="OFFSETregu"" >> p01_segy2ns.sh
}

func_gen_raytracing(){
	rm p02_isort.sh
	rm p02_ttirt.sh
	rm p02_qisort.sh
	rm p02_qttirt.sh

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	vel=$(grep "^vel=" "$PROJ_FILE" | cut -d= -f2)
	qvel=$(grep "^qvel=" "$PROJ_FILE" | cut -d= -f2)

	hostfile=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	nodelist=()
	for i in `cat ./${hostfile}`
	do
		nodelist+=($i)
	done
	hostcount=${#nodelist[@]}

	aperturex=$(grep "^aperturex=" "$PROJ_FILE" | cut -d= -f2)
	aperturey=$(grep "^aperturey=" "$PROJ_FILE" | cut -d= -f2)
	depth=$(grep "^ez=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	ttdir=$(grep "^ttdir=" "$PROJ_FILE" | cut -d= -f2)
	dipx=$(grep "^dipx=" "$PROJ_FILE" | cut -d= -f2)
	dipy=$(grep "^dipy=" "$PROJ_FILE" | cut -d= -f2)
	eps=$(grep "^eps=" "$PROJ_FILE" | cut -d= -f2)
	delta=$(grep "^delta=" "$PROJ_FILE" | cut -d= -f2)

	echo "#!/bin/bash" >> p02_isort.sh
	echo " " >> p02_isort.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p02_isort.sh

	if [[ $dimension == 2 ]]; then	
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=2 outdir=$modeldir/iso opt=0 vpfile=$vel key=IL,XL map=189l,193l" >> p02_isort.sh
		echo "echo \"${Point3}\" >> $modeldir/iso/Dictionary" >> p02_isort.sh
	else
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=3 outdir=$modeldir/iso opt=0 vpfile=$vel key=IL,XL map=189l,193l" >> p02_isort.sh
	fi
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> p02_isort.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsrt modeldir=$modeldir/iso outdir=$ttdir/iso  modeltype=1 \\" >> p02_isort.sh
	echo "		aperturex=${aperturex} aperturey=${aperturey} depth=${depth} horz=${datum} dx=100 dy=100 dz=40 sdx=200 sdy=200" >> p02_isort.sh

	echo "#!/bin/bash" >> p02_ttirt.sh
	echo " " >> p02_ttirt.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p02_ttirt.sh

	if [[ $dimension == 2 ]]; then	
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=2 outdir=$modeldir/tti opt=2 vpfile=$vel dipxfile=${dipx} dipyfile=${dipy} epsfile=${eps} deltafile=${delta} key=IL,XL map=189l,193l" >> p02_ttirt.sh
		echo "echo \"${Point3}\" >> $modeldir/iso/Dictionary" >> p02_isort.sh
	else
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=3 outdir=$modeldir/tti opt=2 vpfile=$vel dipxfile=${dipx} dipyfile=${dipy} epsfile=${eps} deltafile=${delta} key=IL,XL map=189l,193l" >> p02_ttirt.sh
	fi
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> p02_ttirt.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsrt modeldir=$modeldir/tti outdir=$ttdir/tti  modeltype=3 \\" >> p02_ttirt.sh
	echo "		aperturex=${aperturex} aperturey=${aperturey} depth=${depth} horz=${datum} dx=100 dy=100 dz=40 sdx=200 sdy=200" >> p02_ttirt.sh

	echo "#!/bin/bash" >> p02_qisort.sh
	echo " " >> p02_qisort.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p02_qisort.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=3 outdir=$modeldir/iso opt=0 vpfile=$vel key=IL,XL map=189l,193l" >> p02_qisort.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns dimension=3 outdir=$modeldir/q opt=0 vpfile=$qvel key=IL,XL map=189l,193l" >> p02_qisort.sh
	echo "mv $modeldir/q/vpData $modeldir/q/qData" >> p02_qisort.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> p02_qisort.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsrt modeldir=$modeldir/iso qdir=$modeldir/q  outdir=$ttdir/qiso  modeltype=1 \\" >> p02_qisort.sh
	echo "		aperturex=${aperturex} aperturey=${aperturey} depth=${depth} horz=${datum} dx=80 dy=500 dz=80 sdx=160 sdy=250" >> p02_qisort.sh

	echo "#!/bin/bash" >> p02_qttirt.sh
	echo " " >> p02_qttirt.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p02_qttirt.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$modeldir/tti opt=2 vpfile=$vel dipxfile=${dipx} dipyfile=${dipy} epsfile=${eps} deltafile=${delta} key=IL,XL map=189l,193l" >> p02_qttirt.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$modeldir/q vpfile=$qvel key=IL,XL map=189l,193l" >> p02_qttirt.sh
	echo "mv $modeldir/q/vpData $modeldir/q/qData" >> p02_qttirt.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> p02_qttirt.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsrt modeldir=$modeldir/tti qdir=$modeldir/q  outdir=$ttdir/qtti  modeltype=3 \\" >> p02_qttirt.sh
	echo "		aperturex=${aperturex} aperturey=${aperturey} depth=${depth} horz=${datum} dx=80 dy=500 dz=80 sdx=160 sdy=250" >> p02_qttirt.sh
}

func_gen_psdm(){
	rm isopsdm.job
	rm ttipsdm.job
	rm qisopsdm.job
	rm qttipsdm.job

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	datadir=$(grep "^datadir=" "$PROJ_FILE" | cut -d= -f2)
	ttdir=$(grep "^ttdir=" "$PROJ_FILE" | cut -d= -f2)
	fx=$(grep "^fx=" "$PROJ_FILE" | cut -d= -f2)
	ex=$(grep "^ex=" "$PROJ_FILE" | cut -d= -f2)
	dx=$(grep "^dx=" "$PROJ_FILE" | cut -d= -f2)
	fy=$(grep "^fy=" "$PROJ_FILE" | cut -d= -f2)
	ey=$(grep "^ey=" "$PROJ_FILE" | cut -d= -f2)
	dy=$(grep "^dy=" "$PROJ_FILE" | cut -d= -f2)
	fz=$(grep "^fz=" "$PROJ_FILE" | cut -d= -f2)
	ez=$(grep "^ez=" "$PROJ_FILE" | cut -d= -f2)
	dz=$(grep "^dz=" "$PROJ_FILE" | cut -d= -f2)
	aperturex=$(grep "^aperturex=" "$PROJ_FILE" | cut -d= -f2)
	aperturey=$(grep "^aperturey=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	offsetstart=$(grep "^offsetstart=" "$PROJ_FILE" | cut -d= -f2)
	offsetinterval=$(grep "^offsetinterval=" "$PROJ_FILE" | cut -d= -f2)
	offsettotal=$(grep "^offsettotal=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	hostfile=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)

	echo "#!/bin/bash" >> isopsdm.job
	echo " " >> isopsdm.job
	echo "source ${curr_dir}/proj.txt > /dev/null" >> isopsdm.job
	echo " " >> isopsdm.job
	echo "v2=\$(hostname)" >> isopsdm.job
	echo " " >> isopsdm.job
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 4 --mca btl_tcp_if_include ib0 \\" >> isopsdm.job
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nspsdmgpu \\" >> isopsdm.job
	echo "		indir=$datadir/sortoffset \\" >> isopsdm.job
	echo "		ttdir=$ttdir/iso \\" >> isopsdm.job
	echo "		fx=${fx} ex=${ex} dx=${dx} fy=${fy} ey=${ey} dy=${dy} fz=${fz} ez=${ez} dz=${dz} \\" >> isopsdm.job
	echo "		gridopt=1\\" >> isopsdm.job
	echo "		aperturex=${aperturex} aperturey=${aperturey} \\" >> isopsdm.job
	echo "		muteangleopt=0 muteangle=40 \\" >> isopsdm.job
	echo "		outdir=$psdmdir/iso \\" >> isopsdm.job
	echo "		offsetstart=${offsetstart} offsetinterval=${offsetinterval} offsettotal=${offsettotal} \\" >> isopsdm.job
	echo "		wtime=6000 jobctrl=1 jobno=-1 device=0,1,2,3 JobType=MJSN \\" >> isopsdm.job
	echo "		horz=${datum} \\" >> isopsdm.job
	echo "		> ${projdir}/log/p03_isopsdm_\${v2}.err 2>&1" >> isopsdm.job

	rm p03_isopsdm.sh
	echo "#!/bin/bash" >>  p03_isopsdm.sh
	echo " " >> p03_isopsdm.sh
	echo "echo \"\"" >> p03_isopsdm.sh


	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> p03_isopsdm.sh
	echo "echo \"[0] run psdm\"" >> p03_isopsdm.sh
	echo "echo \"[1] repeat psdm\"" >> p03_isopsdm.sh
	echo "echo \"[2] kill psdm\"" >> p03_isopsdm.sh
	echo "echo \"\"" >> p03_isopsdm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> p03_isopsdm.sh
	echo "" >> p03_isopsdm.sh
	echo "case \"\$mode\" in" >> p03_isopsdm.sh
	echo "	0)" >> p03_isopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_isopsdm.sh
	echo "		do" >> p03_isopsdm.sh
	echo "			echo \"---- run job on \$i ----\"" >> p03_isopsdm.sh
	echo "			ssh \$i \"bash $curr_dir/isopsdm.job\" &" >> p03_isopsdm.sh
	echo "		done" >> p03_isopsdm.sh
	echo "	;;" >> p03_isopsdm.sh
	echo "	1)" >> p03_isopsdm.sh
	echo "		rm $psdmdir/iso/migration.ctl" >> p03_isopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_isopsdm.sh
	echo "		do" >> p03_isopsdm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> p03_isopsdm.sh
	echo "			ssh \$i \"bash $curr_dir/isopsdm.job\" &" >> p03_isopsdm.sh
	echo "		done" >> p03_isopsdm.sh
	echo "	;;" >> p03_isopsdm.sh
	echo "	2)" >> p03_isopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_isopsdm.sh
	echo "		do" >> p03_isopsdm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> p03_isopsdm.sh
	echo "			ssh \$i \"ps -ef | grep nspsdmgpu | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> p03_isopsdm.sh
	echo "		done" >> p03_isopsdm.sh
	echo "	;;" >> p03_isopsdm.sh
	echo "	*)"  >> p03_isopsdm.sh
	echo "		echo \"Invalid mode\""  >> p03_isopsdm.sh
	echo "		exit 1"  >> p03_isopsdm.sh
	echo "	;;"  >> p03_isopsdm.sh
	echo "esac"  >> p03_isopsdm.sh

	# ------------------------ tti ------------------------ 
	echo "#!/bin/bash" >> ttipsdm.job
	echo " " >> ttipsdm.job
	echo "source ${curr_dir}/proj.txt > /dev/null" >> ttipsdm.job
	echo " " >> ttipsdm.job
	echo "v2=\$(hostname)" >> ttipsdm.job
	echo " " >> ttipsdm.job
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 4 --mca btl_tcp_if_include ib0 \\" >> ttipsdm.job
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nspsdmgpu \\" >> ttipsdm.job
	echo "		indir=$datadir/sortoffset \\" >> ttipsdm.job
	echo "		ttdir=$ttdir/tti modeltype=3 \\" >> ttipsdm.job
	echo "		fx=${fx} ex=${ex} dx=${dx} fy=${fy} ey=${ey} dy=${dy} fz=${fz} ez=${ez} dz=${dz} \\" >> ttipsdm.job
	echo "		gridopt=1 balanceopt=0 obliqueopt=2 \\" >> ttipsdm.job
	echo "		aperturex=${aperturex} aperturey=${aperturey} \\" >> ttipsdm.job
	echo "		outdir=$psdmdir/tti \\" >> ttipsdm.job
	echo "		offsetstart=${offsetstart} offsetinterval=${offsetinterval} offsettotal=${offsettotal} \\" >> ttipsdm.job
	echo "		wtime=6000 jobctrl=1 jobno=-1 device=0,1,2,3 JobType=MJSN \\" >> ttipsdm.job
	echo "		horz=${datum} \\" >> ttipsdm.job
	echo "		> ${projdir}/log/p03_ttipsdm_\${v2}.err 2>&1" >> ttipsdm.job

	rm p03_ttipsdm.sh
	echo "#!/bin/bash" >>  p03_ttipsdm.sh
	echo " " >> p03_ttipsdm.sh
	echo "echo \"\"" >> p03_ttipsdm.sh

	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> p03_ttipsdm.sh
	echo "echo \"[0] run psdm\"" >> p03_ttipsdm.sh
	echo "echo \"[1] repeat psdm\"" >> p03_ttipsdm.sh
	echo "echo \"[2] kill psdm\"" >> p03_ttipsdm.sh
	echo "echo \"\"" >> p03_ttipsdm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> p03_ttipsdm.sh
	echo "" >> p03_ttipsdm.sh
	echo "case \"\$mode\" in" >> p03_ttipsdm.sh
	echo "	0)" >> p03_ttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_ttipsdm.sh
	echo "		do" >> p03_ttipsdm.sh
	echo "			echo \"---- run job on \$i ----\"" >> p03_ttipsdm.sh
	echo "			ssh \$i \"bash $curr_dir/ttipsdm.job\" &" >> p03_ttipsdm.sh
	echo "		done" >> p03_ttipsdm.sh
	echo "	;;" >> p03_ttipsdm.sh
	echo "	1)" >> p03_ttipsdm.sh
	echo "		rm $psdmdir/tti/migration.ctl" >> p03_ttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_ttipsdm.sh
	echo "		do" >> p03_ttipsdm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> p03_ttipsdm.sh
	echo "			ssh \$i \"bash $curr_dir/ttipsdm.job\" &" >> p03_ttipsdm.sh
	echo "		done" >> p03_ttipsdm.sh
	echo "	;;" >> p03_ttipsdm.sh
	echo "	2)" >> p03_ttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_ttipsdm.sh
	echo "		do" >> p03_ttipsdm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> p03_ttipsdm.sh
	echo "			ssh \$i \"ps -ef | grep nspsdmgpu | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> p03_ttipsdm.sh
	echo "		done" >> p03_ttipsdm.sh
	echo "	;;" >> p03_ttipsdm.sh
	echo "	*)"  >> p03_ttipsdm.sh
	echo "		echo \"Invalid mode\""  >> p03_ttipsdm.sh
	echo "		exit 1"  >> p03_ttipsdm.sh
	echo "	;;"  >> p03_ttipsdm.sh
	echo "esac"  >> p03_ttipsdm.sh

	# ------------------------ qiso ------------------------ 
	echo "#!/bin/bash" >> qisopsdm.job
	echo " " >> qisopsdm.job
	echo "source ${curr_dir}/proj.txt > /dev/null" >> qisopsdm.job
	echo " " >> qisopsdm.job
	echo "v2=\$(hostname)" >> qisopsdm.job
	echo " " >> qisopsdm.job
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 4 --mca btl_tcp_if_include ib0 \\" >> qisopsdm.job
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nspsdmgpu \\" >> qisopsdm.job
	echo "		indir=$datadir/sortoffset \\" >> qisopsdm.job
	echo "		ttdir=$ttdir/qiso qopt=1 \\" >> qisopsdm.job
	echo "		fx=${fx} ex=${ex} dx=${dx} fy=${fy} ey=${ey} dy=${dy} fz=${fz} ez=${ez} dz=${dz} \\" >> qisopsdm.job
	echo "		gridopt=1 balanceopt=0\\" >> qisopsdm.job
	echo "		aperturex=${aperturex} aperturey=${aperturey} \\" >> qisopsdm.job
	echo "		muteangleopt=0 muteangle=40 \\" >> qisopsdm.job
	echo "		outdir=$psdmdir/qiso \\" >> qisopsdm.job
	echo "		offsetstart=${offsetstart} offsetinterval=${offsetinterval} offsettotal=${offsettotal} \\" >> qisopsdm.job
	echo "		wtime=6000 jobctrl=1 jobno=-1 device=0,1,2,3 JobType=MJSN \\" >> qisopsdm.job
	echo "		horz=${datum} \\" >> qisopsdm.job
	echo "		> ${projdir}/log/p03_qisopsdm_\${v2}.err 2>&1" >> qisopsdm.job

	rm p03_qisopsdm.sh
	echo "#!/bin/bash" >>  p03_qisopsdm.sh
	echo " " >> p03_qisopsdm.sh
	echo "echo \"\"" >> p03_qisopsdm.sh


	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> p03_qisopsdm.sh
	echo "echo \"[0] run psdm\"" >> p03_qisopsdm.sh
	echo "echo \"[1] repeat psdm\"" >> p03_qisopsdm.sh
	echo "echo \"[2] kill psdm\"" >> p03_qisopsdm.sh
	echo "echo \"\"" >> p03_qisopsdm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> p03_qisopsdm.sh
	echo "" >> p03_qisopsdm.sh
	echo "case \"\$mode\" in" >> p03_qisopsdm.sh
	echo "	0)" >> p03_qisopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qisopsdm.sh
	echo "		do" >> p03_qisopsdm.sh
	echo "			echo \"---- run job on \$i ----\"" >> p03_qisopsdm.sh
	echo "			ssh \$i \"bash $curr_dir/qisopsdm.job\" &" >> p03_qisopsdm.sh
	echo "		done" >> p03_qisopsdm.sh
	echo "	;;" >> p03_qisopsdm.sh
	echo "	1)" >> p03_qisopsdm.sh
	echo "		rm $psdmdir/qiso/migration.ctl" >> p03_qisopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qisopsdm.sh
	echo "		do" >> p03_qisopsdm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> p03_qisopsdm.sh
	echo "			ssh \$i \"bash $curr_dir/qisopsdm.job\" &" >> p03_qisopsdm.sh
	echo "		done" >> p03_qisopsdm.sh
	echo "	;;" >> p03_qisopsdm.sh
	echo "	2)" >> p03_qisopsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qisopsdm.sh
	echo "		do" >> p03_qisopsdm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> p03_qisopsdm.sh
	echo "			ssh \$i \"ps -ef | grep nspsdmgpu | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> p03_qisopsdm.sh
	echo "		done" >> p03_qisopsdm.sh
	echo "	;;" >> p03_qisopsdm.sh
	echo "	*)"  >> p03_qisopsdm.sh
	echo "		echo \"Invalid mode\""  >> p03_qisopsdm.sh
	echo "		exit 1"  >> p03_qisopsdm.sh
	echo "	;;"  >> p03_qisopsdm.sh
	echo "esac"  >> p03_qisopsdm.sh

	# ------------------------ qtti ------------------------ 
	echo "#!/bin/bash" >> qttipsdm.job
	echo " " >> qttipsdm.job
	echo "source ${curr_dir}/proj.txt > /dev/null" >> qttipsdm.job
	echo " " >> qttipsdm.job
	echo "v2=\$(hostname)" >> qttipsdm.job
	echo " " >> qttipsdm.job
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 2 --mca btl_tcp_if_include ib0 \\" >> qttipsdm.job
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nspsdmgpu \\" >> qttipsdm.job
	echo "		indir=$datadir/sortoffset \\" >> qttipsdm.job
	echo "		ttdir=$ttdir/qtti modeltype=3 qopt=1 fc=15 fclph=50 \\" >> qttipsdm.job
	echo "		fx=${fx} ex=${ex} dx=${dx} fy=${fy} ey=${ey} dy=${dy} fz=${fz} ez=${ez} dz=${dz} \\" >> qttipsdm.job
	echo "		gridopt=1 balanceopt=0 obliqueopt=2 \\" >> qttipsdm.job
	echo "		aperturex=${aperturex} aperturey=${aperturey} \\" >> ttipsdm.job
	echo "		outdir=$psdmdir/qtti \\" >> qttipsdm.job
	echo "		offsetstart=${offsetstart} offsetinterval=${offsetinterval} offsettotal=${offsettotal} \\" >> qttipsdm.job
	echo "		wtime=6000 jobctrl=1 jobno=-1 device=0,1 JobType=MJSN \\" >> qttipsdm.job
	echo "		horz=${datum} \\" >> qttipsdm.job
	echo "		> ${projdir}/log/p03_qttipsdm_\${v2}.err 2>&1" >> qttipsdm.job

	rm p03_qttipsdm.sh
	echo "#!/bin/bash" >>  p03_qttipsdm.sh
	echo " " >> p03_qttipsdm.sh
	echo "echo \"\"" >> p03_qttipsdm.sh

	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> p03_qttipsdm.sh
	echo "echo \"[0] run psdm\"" >> p03_qttipsdm.sh
	echo "echo \"[1] repeat psdm\"" >> p03_qttipsdm.sh
	echo "echo \"[2] kill psdm\"" >> p03_qttipsdm.sh
	echo "echo \"\"" >> p03_qttipsdm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> p03_qttipsdm.sh
	echo "" >> p03_qttipsdm.sh
	echo "case \"\$mode\" in" >> p03_qttipsdm.sh
	echo "	0)" >> p03_qttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qttipsdm.sh
	echo "		do" >> p03_qttipsdm.sh
	echo "			echo \"---- run job on \$i ----\"" >> p03_qttipsdm.sh
	echo "			ssh \$i \"bash $curr_dir/qttipsdm.job\" &" >> p03_qttipsdm.sh
	echo "		done" >> p03_qttipsdm.sh
	echo "	;;" >> p03_qttipsdm.sh
	echo "	1)" >> p03_qttipsdm.sh
	echo "		rm $psdmdir/qtti/migration.ctl" >> p03_qttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qttipsdm.sh
	echo "		do" >> p03_qttipsdm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> p03_qttipsdm.sh
	echo "			ssh \$i \"bash $curr_dir/qttipsdm.job\" &" >> p03_qttipsdm.sh
	echo "		done" >> p03_qttipsdm.sh
	echo "	;;" >> p03_qttipsdm.sh
	echo "	2)" >> p03_qttipsdm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> p03_qttipsdm.sh
	echo "		do" >> p03_qttipsdm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> p03_qttipsdm.sh
	echo "			ssh \$i \"ps -ef | grep nspsdmgpu | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> p03_qttipsdm.sh
	echo "		done" >> p03_qttipsdm.sh
	echo "	;;" >> p03_qttipsdm.sh
	echo "	*)"  >> p03_qttipsdm.sh
	echo "		echo \"Invalid mode\""  >> p03_qttipsdm.sh
	echo "		exit 1"  >> p03_qttipsdm.sh
	echo "	;;"  >> p03_qttipsdm.sh
	echo "esac"  >> p03_qttipsdm.sh
}

func_gen_gath(){

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)

	rm p04_isogath.sh
	echo "#!/bin/bash" >>  p04_isogath.sh
	echo " " >> p04_isogath.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p04_isogath.sh
	echo " " >> p04_isogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsgather path=$psdmdir/iso  outdir=$psdmdir/iso/gather" >> p04_isogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAngleMute indir=$psdmdir/iso/gather modeldir=$modeldir/iso horz=$datum angle=40 binfilename=gather.bin outdir=$psdmdir/iso/gather/anmute" >> p04_isogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/iso/gather/anmute key=IL,XL,OFFSET map=17l,21l,37l binfilename=gather.bin out=$projdir/sgy/gath_iso_${major}_${minor}_${patch}.sgy" >> p04_isogath.sh

	rm p04_ttigath.sh
	echo "#!/bin/bash" >>  p04_ttigath.sh
	echo " " >> p04_ttigath.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p04_ttigath.sh
	echo " " >> p04_ttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsgather path=$psdmdir/tti  outdir=$psdmdir/tti/gather" >> p04_ttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAngleMute indir=$psdmdir/tti/gather modeldir=$modeldir/tti horz=$datum angle=40 binfilename=gather.bin outdir=$psdmdir/tti/gather/anmute" >> p04_ttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/tti/gather/anmute key=IL,XL,OFFSET map=17l,21l,37l binfilename=gather.bin out=$projdir/sgy/gath_tti_${major}_${minor}_${patch}.sgy" >> p04_ttigath.sh

	rm p04_qisogath.sh
	echo "#!/bin/bash" >>  p04_qisogath.sh
	echo " " >> p04_qisogath.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p04_qisogath.sh
	echo " " >> p04_qisogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsgather path=$psdmdir/qiso  outdir=$psdmdir/qiso/gather" >> p04_qisogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAngleMute indir=$psdmdir/qiso/gather modeldir=$modeldir/iso horz=$datum angle=40 binfilename=gather.bin outdir=$psdmdir/qiso/gather/anmute" >> p04_qisogath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/qiso/gather/anmute key=IL,XL,OFFSET map=17l,21l,37l binfilename=gather.bin out=$projdir/sgy/gath_qiso_${major}_${minor}_${patch}.sgy" >> p04_qisogath.sh

	rm p04_qttigath.sh
	echo "#!/bin/bash" >>  p04_qttigath.sh
	echo " " >> p04_qttigath.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p04_qttigath.sh
	echo " " >> p04_qttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsgather path=$psdmdir/qtti  outdir=$psdmdir/qtti/gather" >> p04_qttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAngleMute indir=$psdmdir/qtti/gather modeldir=$modeldir/tti horz=$datum angle=40 binfilename=gather.bin outdir=$psdmdir/qtti/gather/anmute" >> p04_qttigath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/qtti/gather/anmute key=IL,XL,OFFSET map=17l,21l,37l binfilename=gather.bin out=$projdir/sgy/gath_qtti_${major}_${minor}_${patch}.sgy" >> p04_qttigath.sh
}

func_gen_stack(){

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)

	rm p05_isostack.sh
	echo "#!/bin/bash" >>  p05_isostack.sh
	echo " " >> p05_isostack.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p05_isostack.sh
	echo " " >> p05_isostack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssimplestack indir=$psdmdir/iso/gather/anmute binfilename=gather.bin outdir=$psdmdir/iso/stack key=OFFSET" >> p05_isostack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/iso/stack key=IL,XL map=17l,21l binfilename=gather.bin out=$projdir/sgy/stack_iso_${major}_${minor}_${patch}.sgy" >> p05_isostack.sh

	rm p05_ttistack.sh
	echo "#!/bin/bash" >>  p05_ttistack.sh
	echo " " >> p05_ttistack.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p05_ttistack.sh
	echo " " >> p05_ttistack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssimplestack indir=$psdmdir/tti/gather/anmute binfilename=gather.bin outdir=$psdmdir/tti/stack key=OFFSET" >> p05_ttistack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/tti/stack key=IL,XL map=17l,21l binfilename=gather.bin out=$projdir/sgy/stack_tti_${major}_${minor}_${patch}.sgy" >> p05_ttistack.sh

	rm p05_qisostack.sh
	echo "#!/bin/bash" >>  p05_qisostack.sh
	echo " " >> p05_qisostack.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p05_qisostack.sh
	echo " " >> p05_qisostack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssimplestack indir=$psdmdir/qiso/gather/anmute binfilename=gather.bin outdir=$psdmdir/qiso/stack key=OFFSET" >> p05_qisostack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/qiso/stack key=IL,XL map=17l,21l binfilename=gather.bin out=$projdir/sgy/stack_qiso_${major}_${minor}_${patch}.sgy" >> p05_qisostack.sh

	rm p05_qttistack.sh
	echo "#!/bin/bash" >>  p05_qttistack.sh
	echo " " >> p05_qttistack.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> p05_qttistack.sh
	echo " " >> p05_qttistack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nssimplestack indir=$psdmdir/qtti/gather/anmute binfilename=gather.bin outdir=$psdmdir/qtti/stack key=OFFSET" >> p05_qttistack.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$psdmdir/qtti/stack key=IL,XL map=17l,21l binfilename=gather.bin out=$projdir/sgy/stack_qtti_${major}_${minor}_${patch}.sgy" >> p05_qttistack.sh
}

func_gen_readtomostk(){
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	tomostk=$(grep "^tomostk=" "$PROJ_FILE" | cut -d= -f2)

	rm t01_isoreadstk.sh

	echo "#!/bin/bash" >> t01_isoreadstk.sh
	echo " " >> t01_isoreadstk.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t01_isoreadstk.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$tomostkdir/iso/stack/ opt=0 vpfile=$tomostk key=IL,XL map=189l,193l" >> t01_isoreadstk.sh
	echo "mv $tomostkdir/iso/stack/vpData $tomostkdir/iso/stack/gather.bin" >> t01_isoreadstk.sh
}

func_gen_readtomomodel(){
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	vel=$(grep "^vel=" "$PROJ_FILE" | cut -d= -f2)
	tomostk=$(grep "^tomostk=" "$PROJ_FILE" | cut -d= -f2)

	rm t02_isoreadmodel.sh

	echo "#!/bin/bash" >> t02_isoreadmodel.sh
	echo " " >> t02_isoreadmodel.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t02_isoreadmodel.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$modeldir/iso/ opt=0 vpfile=$vel key=IL,XL map=189l,193l" >> t02_isoreadmodel.sh
}

func_gen_readtomogath(){
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	vel=$(grep "^vel=" "$PROJ_FILE" | cut -d= -f2)
	tomostk=$(grep "^tomostk=" "$PROJ_FILE" | cut -d= -f2)
	tomogath=$(grep "^tomogath=" "$PROJ_FILE" | cut -d= -f2)
	tomogathdir=$(grep "^tomogathdir=" "$PROJ_FILE" | cut -d= -f2)
	tomogath_key=$(grep "^tomogath_key=" "$PROJ_FILE" | cut -d= -f2)
	tomogath_map=$(grep "^tomogath_map=" "$PROJ_FILE" | cut -d= -f2)
	tomogath_size=$(grep "^tomogath_size=" "$PROJ_FILE" | cut -d= -f2)
	tomogath_delta=$(grep "^tomogath_delta=" "$PROJ_FILE" | cut -d= -f2)
	tomogath_origin=$(grep "^tomogath_origin=" "$PROJ_FILE" | cut -d= -f2)

	rm t03_isoreadgath.sh

	echo "#!/bin/bash" >> t03_isoreadgath.sh
	echo " " >> t03_isoreadgath.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t03_isoreadgath.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segy2nsregular outdir=$tomogathdir/iso/gather/anmute tape=$tomogath outbinfilename=gather.bin key=${tomogath_key} map=${tomogath_map} Size=${tomogath_size} Delta=${tomogath_delta} Origin=${tomogath_origin}" >> t03_isoreadgath.sh
}

func_gen_attrb() {
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)

	rm t04_isoattrb.sh
	echo "#!/bin/bash" >>  t04_isoattrb.sh
	echo " " >> t04_isoattrb.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t04_isoattrb.sh
	echo " " >> t04_isoattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$tomostkdir/iso/stack  binfilename=gather.bin mutetpye=1 horz=$datum outdir=$tomostkdir/iso/stack/mute outbinfilename=Bin" >> t04_isoattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/iso/stack/mute outdir=$tomostkdir/iso/attrb attrib=dipx binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_isoattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/iso/stack/mute outdir=$tomostkdir/iso/attrb attrib=dipy binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_isoattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/iso/stack/mute outdir=$tomostkdir/iso/attrb attrib=ssemb binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_isoattrb.sh

	rm t04_ttiattrb.sh
	echo "#!/bin/bash" >>  t04_ttiattrb.sh
	echo " " >> t04_ttiattrb.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t04_ttiattrb.sh
	echo " " >> t04_ttiattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$tomostkdir/tti/stack  binfilename=gather.bin mutetpye=1 horz=$datum outdir=$tomostkdir/tti/stack/mute outbinfilename=Bin" >> t04_ttiattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/tti/stack/mute outdir=$tomostkdir/tti/attrb attrib=dipx binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_ttiattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/tti/stack/mute outdir=$tomostkdir/tti/attrb attrib=dipy binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_ttiattrb.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsStructAttrib indir=$tomostkdir/tti/stack/mute outdir=$tomostkdir/tti/attrb attrib=ssemb binfilename=Bin winx=200 winy=200 winz=60 anglemin=-60 anglemax=60"  >> t04_ttiattrb.sh
}


func_gen_mask() {
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	bottom=$(grep "^bottom=" "$PROJ_FILE" | cut -d= -f2)

	rm t05_isomask.sh
	echo "#!/bin/bash" >>  t05_isomask.sh
	echo " " >> t05_isomask.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t05_isomask.sh
	echo " " >> t05_isomask.sh

	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$modeldir/iso outdir=$modeldir/iso/mute horz=$datum mutetype=1 outbinfilename=Bin binfilename=vpData" >> t05_isomask.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$modeldir/iso/mute outdir=$modeldir/iso/mute2 horz=$bottom mutetype=2 outbinfilename=Bin binfilename=Bin" >> t05_isomask.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAmpThres indir=$modeldir/iso/mute2 outdir=$modeldir/iso/mask min=100 max=9999 replace=1 outbinfilename=Bin binfilename=Bin" >> t05_isomask.sh

	rm t05_ttimask.sh
	echo "#!/bin/bash" >>  t05_ttimask.sh
	echo " " >> t05_ttimask.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t05_ttimask.sh
	echo " " >> t05_ttimask.sh

	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$modeldir/tti outdir=$modeldir/tti/mute horz=$datum mutetype=1 outbinfilename=Bin binfilename=vpData" >> t05_ttimask.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsHorzMute indir=$modeldir/tti/mute outdir=$modeldir/tti/mute2 horz=$bottom mutetype=2 outbinfilename=Bin binfilename=Bin" >> t05_ttimask.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAmpThres indir=$modeldir/tti/mute2 outdir=$modeldir/tti/mask min=100 max=9999 replace=1 outbinfilename=Bin binfilename=Bin" >> t05_ttimask.sh
}

func_gen_autopicker() {
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomogathdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	bottom=$(grep "^bottom=" "$PROJ_FILE" | cut -d= -f2)
	hostfile=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)

	nodelist=()
	for i in `cat ./${hostfile}`
	do
		nodelist+=($i)
	done
	hostcount=${#nodelist[@]}

	rm t06_isopick.sh
	echo "#!/bin/bash" >>  t06_isopick.sh
	echo " " >> t06_isopick.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t06_isopick.sh
	echo " " >> t06_isopick.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t06_isopick.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsSembDepth indir=$tomogathdir/iso/gather/anmute binfilename=gather.bin outdir=$tomogathdir/iso/rmo horz=$datum mutestart=0.05 mutelength=4000 fa=-0.60 da=0.02 na=60 outbinfilename=Bin odr=2 trmin=8 nsmooth=10 nsmooth2=20" >> t06_isopick.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t06_isopick.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAutopicker indir=$tomogathdir/iso/rmo outdir=$tomogathdir/iso/pick horz=$datum dzpick=20 maxdepth=10000 binfilename=Bin odr=2 shift=0" >> t06_isopick.sh

	rm t06_ttipick.sh
	echo "#!/bin/bash" >>  t06_ttipick.sh
	echo " " >> t06_ttipick.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t06_ttipick.sh
	echo " " >> t06_ttipick.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t06_ttipick.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsSembDepth indir=$tomogathdir/tti/gather/anmute binfilename=gather.bin outdir=$tomogathdir/tti/rmo horz=$datum mutestart=0.05 mutelength=3000 fa=-0.30 da=0.01 na=61 outbinfilename=Bin odr=2 trmin=8 nsmooth=10 nsmooth2=20" >> t06_ttipick.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t06_ttipick.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsAutopicker indir=$tomogathdir/tti/rmo outdir=$tomogathdir/tti/pick horz=$datum dzpick=50 maxdepth=10000 binfilename=Bin odr=2 shift=0" >> t06_ttipick.sh
}

func_gen_tomoinv() {
	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	psdmdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomogathdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomostkdir=$(grep "^psdmdir=" "$PROJ_FILE" | cut -d= -f2)
	tomodir=$(grep "^tomodir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	bottom=$(grep "^bottom=" "$PROJ_FILE" | cut -d= -f2)
	tomopick=$(grep "^tomopick=" "$PROJ_FILE" | cut -d= -f2)
	hostfile=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)

	nodelist=()
	for i in `cat ./${hostfile}`
	do
		nodelist+=($i)
	done
	hostcount=${#nodelist[@]}

	rm t07_isotomo.sh
	echo "#!/bin/bash" >>  t07_isotomo.sh
	echo " " >> t07_isotomo.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t07_isotomo.sh
	echo " " >> t07_isotomo.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoPickGen indir=$tomostkdir/iso/stack alphadir=$tomogathdir/iso/pick/res${tomopick} azimuth=0 xmin=0 minzdist=20 xlinc=1 ilinc=1 \\" >> t07_isotomo.sh
	echo "		perc=90 alphamin=-0.40 alphamax=0.40 sembmin=0.05 maxresid=500 binfilename=gather.bin tomofile=$tomogathdir/iso/pick/res${tomopick}.tomopick" >> t07_isotomo.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_isotomo.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoRayTracer modeldir=$modeldir/iso modeltype=0 tomofile=$tomogathdir/iso/pick/res${tomopick}.tomopick.pick \\" >> t07_isotomo.sh
	echo "		souz=$datum recz=$datum maxtime=12000 dzstep=40 maxangle=80 dipx=$tomostkdir/iso/attrb" >> t07_isotomo.sh
	if [[ $dimension == 2 ]]; then	
		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 1 --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_isotomo.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoInversion modeldir=$modeldir/iso modeltype=1 tomofile=$tomogathdir/iso/pick/res${tomopick}.tomopick.ray outdir=$tomodir/iso/ updateopt=1  wtpwr=1 niter=500 \\" >> t07_isotomo.sh
		echo "		percmin=-7 percmax=7 celldx=200 celldy=200 celldz=40 reguwt=0.3 reguwteps=2 regugrad=2.5 invmask=$modeldir/iso/mask invmaskopt=0 geology=1 sspwr=0.2 ssemb=$tomostkdir/iso/attrb dipx=$tomostkdir/iso/attrb" >> t07_isotomo.sh
	else
		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 1 --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_isotomo.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoInversion modeldir=$modeldir/iso modeltype=1 tomofile=$tomogathdir/iso/pick/res${tomopick}.tomopick.ray outdir=$tomodir/iso/ updateopt=1  wtpwr=1 niter=500 \\" >> t07_isotomo.sh
		echo "		percmin=-7 percmax=7 celldx=200 celldy=200 celldz=40 reguwt=0.3 reguwteps=2 regugrad=2.5 invmask=$modeldir/iso/mask invmaskopt=0 geology=1 sspwr=0.2 ssemb=$tomostkdir/iso/attrb dipx=$tomostkdir/iso/attrb dipy=$tomostkdir/iso/attrb dipy=$tomostkdir/iso/attrb dipy=$tomostkdir/iso/attrb" >> t07_isotomo.sh
	fi
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$tomodir/iso/ key=IL,XL map=17l,21l binfilename=dv.bin out=$projdir/sgy/tomo_iso_${major}_${minor}_${patch}.sgy" >> t07_isotomo.sh

	rm t07_ttitomo.sh
	echo "#!/bin/bash" >>  t07_ttitomo.sh
	echo " " >> t07_ttitomo.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> t07_ttitomo.sh
	echo " " >> t07_ttitomo.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoPickGen indir=$tomostkdir/tti/stack alphadir=$tomogathdir/tti/pick/res${tomopick} azimuth=0 xmin=0 minzdist=20 xlinc=4 ilinc=4 \\" >> t07_ttitomo.sh
	echo "		perc=90 alphamin=-0.20 alphamax=0.20 sembmin=0.1 maxresid=500 binfilename=gather.bin tomofile=$tomogathdir/tti/pick/res${tomopick}.tomopick" >> t07_ttitomo.sh
	echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np ${hostcount} --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_ttitomo.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoRayTracer modeldir=$modeldir/tti modeltype=3 tomofile=$tomogathdir/tti/pick/res${tomopick}.tomopick.pick \\" >> t07_ttitomo.sh
	echo "		souz=$datum recz=$datum maxtime=12000 dzstep=40 maxangle=80 dipx=$tomostkdir/tti/attrb" >> t07_ttitomo.sh
	if [[ $dimension == 2 ]]; then	
		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 1 --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_ttitomo.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoInversion modeldir=$modeldir/tti modeltype=3 tomofile=$tomogathdir/tti/pick/res${tomopick}.tomopick.ray outdir=$tomodir/tti/ updateopt=1  wtpwr=1 niter=500 \\" >> t07_ttitomo.sh
		echo "		percmin=-5 percmax=5 celldx=200 celldy=200 celldz=40 reguwt=0.3 reguwteps=2 regugrad=2.5 invmask=$modeldir/tti/mask invmaskopt=0 geology=1 sspwr=0.2 ssemb=$tomostkdir/tti/attrb dipx=$tomostkdir/tti/attrb" >> t07_ttitomo.sh
	else
		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 1 --hostfile ${hostfile} --mca btl_tcp_if_include ib0 \\" >> t07_ttitomo.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/tomoInversion modeldir=$modeldir/tti modeltype=3 tomofile=$tomogathdir/tti/pick/res${tomopick}.tomopick.ray outdir=$tomodir/tti/ updateopt=1  wtpwr=1 niter=500 \\" >> t07_ttitomo.sh
		echo "		percmin=-5 percmax=5 celldx=200 celldy=200 celldz=40 reguwt=0.3 reguwteps=2 regugrad=2.5 invmask=$modeldir/tti/mask invmaskopt=0 geology=1 sspwr=0.2 ssemb=$tomostkdir/tti/attrb dipx=$tomostkdir/tti/attrb dipy=$tomostkdir/iso/attrb" >> t07_ttitomo.sh
	fi
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$tomodir/tti/ key=IL,XL map=17l,21l binfilename=dv.bin out=$projdir/sgy/tomo_tti_${major}_${minor}_${patch}.sgy" >> t07_ttitomo.sh

}


#----------------------------------------------------
# rtm
#----------------------------------------------------

func_gen_segyread4rtm(){
	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)

	rm -rf $currdir/rtmjobs01/*
	mkdir $currdir/rtmjobs01/

	sgylist=$(grep "^rtmdata=" "$PROJ_FILE" | cut -d= -f2)
	sgylist=${sgylist%,}
	IFS=',' read -r -a files <<< "$sgylist"
	filecount=${#files[@]}

	
	nodelist=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	mapfile -t nodes < $nodelist	
	nodecount=${#nodes[@]}

	base=$(( filecount / nodecount))
	extra=$(( filecount % nodecount))

	declare -a file_per_node

	index=0
	for ((i=0; i<nodecount; i++)); do
		count=$base
		if (( i < extra )); then
			((count++))		
		fi
	
		slice=( "${files[@]:index:count}" )
		file_per_node[$i]=$(IFS=','; echo "${slice[*]}")
		
		index=$(( index + count ))
		echo "#!/bin/bash" >> $currdir/rtmjobs01/job_${nodes[$i]}.sh
		echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/rtmjobs01/job_${nodes[$i]}.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segy2ns outdir=$projdir/data/rtm/$minor/${nodes[$i]}/ tape=${file_per_node[$i]} key=FFID,CHANNEL map=9l,13l > ${projdir}/log/rtmjobs01_${nodes[$i]}.err 2>&1" >> $currdir/rtmjobs01/job_${nodes[$i]}.sh
	done
	
	rm r01_segyin.sh
	echo "#!/bin/bash" >> r01_segyin.sh
	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> r01_segyin.sh
	echo "echo \"[0] run \"" >> r01_segyin.sh
	echo "echo \"[1] repeat \"" >> r01_segyin.sh
	echo "echo \"[2] kill \"" >> r01_segyin.sh
	echo "echo \"\"" >> r01_segyin.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> r01_segyin.sh
	echo "" >> r01_segyin.sh
	echo "case \"\$mode\" in" >> r01_segyin.sh
	echo "	0)" >> r01_segyin.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r01_segyin.sh
	echo "		do" >> r01_segyin.sh
	echo "			echo \"---- run job on \$i ----\"" >> r01_segyin.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs01/job_\$i.sh\" &" >> r01_segyin.sh
	echo "		done" >> r01_segyin.sh
	echo "	;;" >> r01_segyin.sh
	echo "	1)" >> r01_segyin.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r01_segyin.sh
	echo "		do" >> r01_segyin.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> r01_segyin.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs01/job_\$i.sh\" &" >> r01_segyin.sh
	echo "		done" >> r01_segyin.sh
	echo "	;;" >> r01_segyin.sh
	echo "	2)" >> r01_segyin.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r01_segyin.sh
	echo "		do" >> r01_segyin.sh
	echo "			echo \"---- kill job on \$i ----\"" >> r01_segyin.sh
	echo "			ssh \$i \"ps -ef | grep segy2ns | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> r01_segyin.sh
	echo "		done" >> r01_segyin.sh
	echo "	;;" >> r01_segyin.sh
	echo "	*)"  >> r01_segyin.sh
	echo "		echo \"Invalid mode\""  >> r01_segyin.sh
	echo "		exit 1"  >> r01_segyin.sh
	echo "	;;"  >> r01_segyin.sh
	echo "esac"  >> r01_segyin.sh
}

func_gen_wavelet4rtm() {
	rm r02_wavelet.sh

	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	
	echo "#!/bin/bash" >> $currdir/r02_wavelet.sh
	echo "rm -rf $projdir/wavelet/wavelet30Hz*" >> $currdir/r02_wavelet.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nswavelet f1=0 f2=5 f3=25 f4=30 outdir=$projdir/wavelet/wavelet30Hz ft=-0.5 nt=1000 dt=0.001 opt=6 mode=0 fmax=30" >> $currdir/r02_wavelet.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2su indir=$projdir/wavelet/wavelet30Hz | sufrac power=-1 | su2ns outdir=$projdir/wavelet/wavelet30Hz.integrate1" >> $currdir/r02_wavelet.sh
}

func_gen_readmodel4rtm(){
	rm r03_isoreadmodel.sh
	rm r03_ttireadmodel.sh

	PROJ_FILE="proj.txt"
	curr_dir=$(pwd)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	vel=$(grep "^vel=" "$PROJ_FILE" | cut -d= -f2)
	qvel=$(grep "^qvel=" "$PROJ_FILE" | cut -d= -f2)

	hostfile=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	nodelist=()
	for i in `cat ./${hostfile}`
	do
		nodelist+=($i)
	done
	hostcount=${#nodelist[@]}

	aperturex=$(grep "^aperturex=" "$PROJ_FILE" | cut -d= -f2)
	aperturey=$(grep "^aperturey=" "$PROJ_FILE" | cut -d= -f2)
	depth=$(grep "^ez=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	ttdir=$(grep "^ttdir=" "$PROJ_FILE" | cut -d= -f2)
	dipx=$(grep "^dipx=" "$PROJ_FILE" | cut -d= -f2)
	dipy=$(grep "^dipy=" "$PROJ_FILE" | cut -d= -f2)
	eps=$(grep "^eps=" "$PROJ_FILE" | cut -d= -f2)
	delta=$(grep "^delta=" "$PROJ_FILE" | cut -d= -f2)

	echo "#!/bin/bash" >> r03_isoreadmodel.sh
	echo " " >> r03_isoreadmodel.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> r03_isoreadmodel.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$modeldir/iso opt=0 vpfile=$vel key=IL,XL map=189l,193l" >> r03_isoreadmodel.sh

	echo "#!/bin/bash" >> r03_ttireadmodel.sh
	echo " " >> r03_ttireadmodel.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> r03_ttireadmodel.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/segymodel2ns outdir=$modeldir/tti opt=2 vpfile=$vel dipxfile=${dipx} dipyfile=${dipy} epsfile=${eps} deltafile=${delta} key=IL,XL map=189l,193l" >> r03_ttireadmodel.sh
}

func_gen_run4rtm(){
	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	rm -rf $currdir/rtmjobs04/*
	mkdir $currdir/rtmjobs04/

	nodelist=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	mapfile -t nodes < $nodelist	
	nodecount=${#nodes[@]}


	for ((i=0; i<nodecount; i++)); do
		padded=`printf "%03d" $i`
		echo "#!/bin/bash" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "v2=$(cat /etc/hostname)" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo " " >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "for ((node=0; node<4; node++)); do" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "	${softdir}/novaseisbin/version3877.sync/OPENMP1.4/grtm3daisompi \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		modeldir=$modeldir/iso \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		ensembleid=-1 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		frac=0.0 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		indir=$projdir/data/rtm/$minor/${nodes[$i]}/ \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		dx=40 dy=40 dz=10 dt=0.0005 gridopt=0\\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		ft=-0.5 tmax=6 fmax=30 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		scropt=-1 srcwavelet=$projdir/wavelet/wavelet30Hz.integrate1 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		outdir=$projdir/rtmout/$major.$minor.$patch/iso/${nodes[$i]}/ \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		aperturex=8000 aperturey=8000 depth=10000 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		gpumemsize=30000 cpumemsize=30000 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		tape=/scr01/aio.\$nodes \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		device=\$node \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		horz=$datum rhorz=$datum \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		#echo "		applylap=1 \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		jobcontrol=$projdir/rtmout/$major.$minor.$patch/iso/${nodes[$i]}/rtm.ctl \\" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "		> ${projdir}/log/rtmisojobs04_${nodes[$i]}_\$node.err 2>&1 &" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
		echo "done" >> $currdir/rtmjobs04/isojob_${nodes[$i]}.sh
	done
	
	rm r04_isortm.sh
	echo "#!/bin/bash" >> r04_isortm.sh
	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> r04_isortm.sh
	echo "echo \"[0] run \"" >> r04_isortm.sh
	echo "echo \"[1] repeat \"" >> r04_isortm.sh
	echo "echo \"[2] kill \"" >> r04_isortm.sh
	echo "echo \"\"" >> r04_isortm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> r04_isortm.sh
	echo "" >> r04_isortm.sh
	echo "case \"\$mode\" in" >> r04_isortm.sh
	echo "	0)" >> r04_isortm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_isortm.sh
	echo "		do" >> r04_isortm.sh
	echo "			echo \"---- run job on \$i ----\"" >> r04_isortm.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs04/isojob_\$i.sh\" &" >> r04_isortm.sh
	echo "		done" >> r04_isortm.sh
	echo "	;;" >> r04_isortm.sh
	echo "	1)" >> r04_isortm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_isortm.sh
	echo "		do" >> r04_isortm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> r04_isortm.sh
	echo "			rm $projdir/rtmout/$major.$minor.$patch/iso/\$i/rtm.ctl" >> r04_isortm.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs04/isojob_\$i.sh\" &" >> r04_isortm.sh
	echo "		done" >> r04_isortm.sh
	echo "	;;" >> r04_isortm.sh
	echo "	2)" >> r04_isortm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_isortm.sh
	echo "		do" >> r04_isortm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> r04_isortm.sh
	echo "			ssh \$i \"ps -ef | grep grtm3daisompi | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> r04_isortm.sh
	echo "		done" >> r04_isortm.sh
	echo "	;;" >> r04_isortm.sh
	echo "	*)"  >> r04_isortm.sh
	echo "		echo \"Invalid mode\""  >> r04_isortm.sh
	echo "		exit 1"  >> r04_isortm.sh
	echo "	;;"  >> r04_isortm.sh
	echo "esac"  >> r04_isortm.sh

	for ((i=0; i<nodecount; i++)); do
		padded=`printf "%03d" $i`
		echo "#!/bin/bash" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "v2=$(cat /etc/hostname)" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo " " >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "for ((node=0; node<4; node++)); do" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "	${softdir}/novaseisbin/version3877.sync/OPENMP1.4/grtm3dattimpi \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		modeldir=$modeldir/tti \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		ensembleid=-1 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		frac=0.0 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		indir=$projdir/data/rtm/$minor/${nodes[$i]}/ \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		dx=40 dy=80 dz=10 dt=0.0005 gridopt=0\\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		ft=-0.5 tmax=6 fmax=30 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		scropt=-1 srcwavelet=$projdir/wavelet/wavelet30Hz.integrate1 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		outdir=$projdir/rtmout/$major.$minor.$patch/tti/${nodes[$i]}/ \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		aperturex=8000 aperturey=6000 depth=18000 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		gpumemsize=30000 cpumemsize=30000 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		tape=/scr01/aio.\$nodes \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		device=\$node \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		horz=$datum rhorz=$datum \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		applylap=1 \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		jobcontrol=$projdir/rtmout/$major.$minor.$patch/tti/${nodes[$i]}/rtm.ctl \\" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "		> ${projdir}/log/rtmttijobs04_${nodes[$i]}_\$node.err 2>&1 &" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
		echo "done" >> $currdir/rtmjobs04/ttijob_${nodes[$i]}.sh
	done
	
	rm r04_ttirtm.sh
	echo "#!/bin/bash" >> r04_ttirtm.sh
	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> r04_ttirtm.sh
	echo "echo \"[0] run \"" >> r04_ttirtm.sh
	echo "echo \"[1] repeat \"" >> r04_ttirtm.sh
	echo "echo \"[2] kill \"" >> r04_ttirtm.sh
	echo "echo \"\"" >> r04_ttirtm.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> r04_ttirtm.sh
	echo "" >> r04_ttirtm.sh
	echo "case \"\$mode\" in" >> r04_ttirtm.sh
	echo "	0)" >> r04_ttirtm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_ttirtm.sh
	echo "		do" >> r04_ttirtm.sh
	echo "			echo \"---- run job on \$i ----\"" >> r04_ttirtm.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs04/ttijob_\$i.sh\" &" >> r04_ttirtm.sh
	echo "		done" >> r04_ttirtm.sh
	echo "	;;" >> r04_ttirtm.sh
	echo "	1)" >> r04_ttirtm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_ttirtm.sh
	echo "		do" >> r04_ttirtm.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> r04_ttirtm.sh
	echo "			rm $projdir/rtmout/$major.$minor.$patch/tti/\$i/rtm.ctl" >> r04_ttirtm.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs04/ttijob_\$i.sh\" &" >> r04_ttirtm.sh
	echo "		done" >> r04_ttirtm.sh
	echo "	;;" >> r04_ttirtm.sh
	echo "	2)" >> r04_ttirtm.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r04_ttirtm.sh
	echo "		do" >> r04_ttirtm.sh
	echo "			echo \"---- kill job on \$i ----\"" >> r04_ttirtm.sh
	echo "			ssh \$i \"ps -ef | grep grtm3dattimpi | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> r04_ttirtm.sh
	echo "		done" >> r04_ttirtm.sh
	echo "	;;" >> r04_ttirtm.sh
	echo "	*)"  >> r04_ttirtm.sh
	echo "		echo \"Invalid mode\""  >> r04_ttirtm.sh
	echo "		exit 1"  >> r04_ttirtm.sh
	echo "	;;"  >> r04_ttirtm.sh
	echo "esac"  >> r04_ttirtm.sh
}

func_gen_stack4rtm(){
	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)
	rm -rf $currdir/rtmjobs05/*
	mkdir $currdir/rtmjobs05/

	nodelist=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	mapfile -t nodes < $nodelist	
	nodecount=${#nodes[@]}

	for ((i=0; i<nodecount; i++)); do
		echo "#!/bin/bash" >> $currdir/rtmjobs05/isojob_${nodes[$i]}.sh
		echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/rtmjobs05/isojob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs05/isojob_${nodes[$i]}.sh

		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 40 --mca btl_tcp_if_include ib0 \\" >>$currdir/rtmjobs05/isojob_${nodes[$i]}.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsadd1 path=$projdir/rtmout/$major.$minor.$patch/iso/${nodes[$i]}/ outdir=$projdir/rtmout/$major.$minor.$patch/iso/${nodes[$i]}//stack \\" >> $currdir/rtmjobs05/isojob_${nodes[$i]}.sh
		echo "	resume=1 muteopt=1 mutereferenceopt=1 modeldir=$modeldir/iso device=0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15 JobType=SJMN > ${projdir}/log/rtmisojobs05_${nodes[$i]}.err 2>&1 &" >> $currdir/rtmjobs05/isojob_${nodes[$i]}.sh
	done
	
	rm r05_isostack.sh
	echo "#!/bin/bash" >> r05_isostack.sh
	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> r05_isostack.sh
	echo "echo \"[0] run \"" >> r05_isostack.sh
	echo "echo \"[1] repeat \"" >> r05_isostack.sh
	echo "echo \"[2] kill \"" >> r05_isostack.sh
	echo "echo \"\"" >> r05_isostack.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> r05_isostack.sh
	echo "" >> r05_isostack.sh
	echo "case \"\$mode\" in" >> r05_isostack.sh
	echo "	0)" >> r05_isostack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_isostack.sh
	echo "		do" >> r05_isostack.sh
	echo "			echo \"---- run job on \$i ----\"" >> r05_isostack.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs05/isojob_\$i.sh\" &" >> r05_isostack.sh
	echo "		done" >> r05_isostack.sh
	echo "	;;" >> r05_isostack.sh
	echo "	1)" >> r05_isostack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_isostack.sh
	echo "		do" >> r05_isostack.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> r05_isostack.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs05/isojob_\$i.sh\" &" >> r05_isostack.sh
	echo "		done" >> r05_isostack.sh
	echo "	;;" >> r05_isostack.sh
	echo "	2)" >> r05_isostack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_isostack.sh
	echo "		do" >> r05_isostack.sh
	echo "			echo \"---- kill job on \$i ----\"" >> r05_isostack.sh
	echo "			ssh \$i \"ps -ef | grep nsadd1 | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> r05_isostack.sh
	echo "		done" >> r05_isostack.sh
	echo "	;;" >> r05_isostack.sh
	echo "	*)"  >> r05_isostack.sh
	echo "		echo \"Invalid mode\""  >> r05_isostack.sh
	echo "		exit 1"  >> r05_isostack.sh
	echo "	;;"  >> r05_isostack.sh
	echo "esac"  >> r05_isostack.sh

	for ((i=0; i<nodecount; i++)); do
		echo "#!/bin/bash" >> $currdir/rtmjobs05/ttijob_${nodes[$i]}.sh
		echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/rtmjobs05/ttijob_${nodes[$i]}.sh
		echo "" >> $currdir/rtmjobs05/ttijob_${nodes[$i]}.sh

		echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 40 --mca btl_tcp_if_include ib0 \\" >>$currdir/rtmjobs05/ttijob_${nodes[$i]}.sh
		echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/nsadd1 path=$projdir/rtmout/$major.$minor.$patch/tti/${nodes[$i]}/ outdir=$projdir/rtmout/$major.$minor.$patch/tti/${nodes[$i]}//stack \\" >> $currdir/rtmjobs05/ttijob_${nodes[$i]}.sh
		echo "	resume=1 muteopt=1 mutereferenceopt=1 modeldir=$modeldir/tti device=0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15 JobType=SJMN > ${projdir}/log/rtmttijobs05_${nodes[$i]}.err 2>&1 &" >> $currdir/rtmjobs05/ttijob_${nodes[$i]}.sh
	done
	
	rm r05_ttistack.sh
	echo "#!/bin/bash" >> r05_ttistack.sh
	echo "echo \"[>>>>>>>>>>>>>>Select running mode<<<<<<<<<<<<<<]\"" >> r05_ttistack.sh
	echo "echo \"[0] run \"" >> r05_ttistack.sh
	echo "echo \"[1] repeat \"" >> r05_ttistack.sh
	echo "echo \"[2] kill \"" >> r05_ttistack.sh
	echo "echo \"\"" >> r05_ttistack.sh
	echo "read -p \"Enter your choice [0-2]: \" mode" >> r05_ttistack.sh
	echo "" >> r05_ttistack.sh
	echo "case \"\$mode\" in" >> r05_ttistack.sh
	echo "	0)" >> r05_ttistack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_ttistack.sh
	echo "		do" >> r05_ttistack.sh
	echo "			echo \"---- run job on \$i ----\"" >> r05_ttistack.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs05/ttijob_\$i.sh\" &" >> r05_ttistack.sh
	echo "		done" >> r05_ttistack.sh
	echo "	;;" >> r05_ttistack.sh
	echo "	1)" >> r05_ttistack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_ttistack.sh
	echo "		do" >> r05_ttistack.sh
	echo "			echo \"---- repeat job on \$i ----\"" >> r05_ttistack.sh
	echo "			ssh \$i \"bash $currdir/rtmjobs05/ttijob_\$i.sh\" &" >> r05_ttistack.sh
	echo "		done" >> r05_ttistack.sh
	echo "	;;" >> r05_ttistack.sh
	echo "	2)" >> r05_ttistack.sh
	echo "		for i in \`cat ./${hostfile}\`" >> r05_ttistack.sh
	echo "		do" >> r05_ttistack.sh
	echo "			echo \"---- kill job on \$i ----\"" >> r05_ttistack.sh
	echo "			ssh \$i \"ps -ef | grep nsadd1 | grep -v grep | cut -c 9-15 | xargs kill -9\" &" >> r05_ttistack.sh
	echo "		done" >> r05_ttistack.sh
	echo "	;;" >> r05_ttistack.sh
	echo "	*)"  >> r05_ttistack.sh
	echo "		echo \"Invalid mode\""  >> r05_ttistack.sh
	echo "		exit 1"  >> r05_ttistack.sh
	echo "	;;"  >> r05_ttistack.sh
	echo "esac"  >> r05_ttistack.sh
}

func_gen_stackall4rtm(){
	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)

	nodelist=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	mapfile -t nodes < $nodelist	
	nodecount=${#nodes[@]}


	rm r06_isostackall.sh
	echo "#!/bin/bash" >> $currdir/r06_isostackall.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/r06_isostackall.sh
	echo "" >> $currdir/r06_isostackall.sh

	
	all_path="$projdir/rtmout/$major.$minor.$patch/iso/${nodes[0]}/stack"

	for ((i=1; i<nodecount; i++)); do
		temp="${all_path},$projdir/rtmout/$major.$minor.$patch/iso/${nodes[$i]}/stack"
		all_path=$temp
	done

	# echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 2 --mca btl_tcp_if_include ib0 \\" >> $currdir/r06_isostackall.sh
	echo "nsadd1 indir=${all_path} pathopt=1 modeldir=$modeldir/iso outdir=$projdir/rtmout/$major.$minor.$patch/iso/allstack" >> $currdir/r06_isostackall.sh

	rm r06_ttistackall.sh
	echo "#!/bin/bash" >> $currdir/r06_ttistackall.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/r06_ttistackall.sh
	echo "" >> $currdir/r06_ttistackall.sh

	
	all_path="$projdir/rtmout/$major.$minor.$patch/tti/${nodes[0]}/stack"

	for ((i=1; i<nodecount; i++)); do
		temp="${all_path},$projdir/rtmout/$major.$minor.$patch/tti/${nodes[$i]}/stack"
		all_path=$temp
	done

	# echo "${softdir}/agt_others/openmpi_1.4.2/bin/mpirun -np 2 --mca btl_tcp_if_include ib0 \\" >> $currdir/r06_ttistackall.sh
	echo "nsadd1 indir=${all_path} pathopt=1 modeldir=$modeldir/tti outdir=$projdir/rtmout/$major.$minor.$patch/tti/allstack" >> $currdir/r06_ttistackall.sh
}

func_gen_segyout4rtm(){
	PROJ_FILE="proj.txt"
	currdir=$(pwd)
	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	softdir=$(grep "^softdir=" "$PROJ_FILE" | cut -d= -f2)
	modeldir=$(grep "^modeldir=" "$PROJ_FILE" | cut -d= -f2)
	datum=$(grep "^datum=" "$PROJ_FILE" | cut -d= -f2)

	nodelist=$(grep "^hostfile=" "$PROJ_FILE" | cut -d= -f2)
	mapfile -t nodes < $nodelist	
	nodecount=${#nodes[@]}

	rm r07_isosegyout.sh
	echo "#!/bin/bash" >> $currdir/r07_isosegyout.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/r07_isosegyout.sh
	echo "" >> $currdir/r07_isosegyout.sh

	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$projdir/rtmout/$major.$minor.$patch/iso/allstack/ key=IL,XL map=17l,21l binfilename=image.bin out=$projdir/sgy/rtmimg_iso_${major}_${minor}_${patch}.sgy" >> r07_isosegyout.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$projdir/rtmout/$major.$minor.$patch/iso/allstack/ key=IL,XL map=17l,21l binfilename=illum.bin out=$projdir/sgy/rtmill_iso_${major}_${minor}_${patch}.sgy" >> r07_isosegyout.sh

	rm r07_ttisegyout.sh
	echo "#!/bin/bash" >> $currdir/r07_ttisegyout.sh
	echo "source ${curr_dir}/proj.txt > /dev/null" >> $currdir/r07_ttisegyout.sh
	echo "" >> $currdir/r07_ttisegyout.sh

	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$projdir/rtmout/$major.$minor.$patch/tti/allstack/ key=IL,XL map=17l,21l binfilename=image.bin out=$projdir/sgy/rtmimg_tti_${major}_${minor}_${patch}.sgy" >> r07_ttisegyout.sh
	echo "${softdir}/novaseisbin/version3877.sync/OPENMP1.4/ns2segy indir=$projdir/rtmout/$major.$minor.$patch/tti/allstack/ key=IL,XL map=17l,21l binfilename=illum.bin out=$projdir/sgy/rtmill_tti_${major}_${minor}_${patch}.sgy" >> r07_ttisegyout.sh
}



func_script_header() {
	clear
	echo "*************************************"
	echo " aps.sh : AGT PSDM & TOMO SCRIPT"
	echo " author : HOUSIAN"
	echo "version : 20260119"
	echo "*************************************"
	echo "  "
}

func_create_dir() {

	projdir=$(grep "^projdir=" "$PROJ_FILE" | cut -d= -f2)
	if [[ $projdir != "null" ]]; then	
		mkdir -p ${projdir}
		mkdir -p ${projdir}/log
	else
		echo "!!!WARNING: must set projdir in proj.txt"
		exit
	fi

	echo "[INFO]  : model ver - major"
	echo "[INFO]  : model sgy - x:73 y:77 inl:189 crl:193, 1x1, 2x2, 4x4...."
	echo "[INFO]  : data ver  - minor"
	echo "[INFO]  : data sgy  - inl:17 crl:21 offset:37 sx:73 sy:77 rx:81 ry:85"

	
	major=$(grep "^major=" "$PROJ_FILE" | cut -d= -f2)
	if [[ $major != "null" ]]; then	
		mkdir -p ${major}
		mkdir -p ${major}/log
	else
		echo "!!!WARNING: must set major in proj.txt"
		exit
	fi
	
	minor=$(grep "^minor=" "$PROJ_FILE" | cut -d= -f2)
	if [[ $minor != "null" ]]; then	
		mkdir -p ${minor}
		mkdir -p ${minor}/log
	else
		echo "!!!WARNING: must set minor in proj.txt"
		exit
	fi
	
	patch=$(grep "^patch=" "$PROJ_FILE" | cut -d= -f2)
	if [[ $patch != "null" ]]; then	
		mkdir -p ${patch}
		mkdir -p ${patch}/log
	else
		echo "!!!WARNING: must set patch in proj.txt"
		exit
	fi
	
	sed -i "s|^datadir=.*|datadir=$projdir/data/$minor|" "$PROJ_FILE"
	sed -i "s|^modeldir=.*|modeldir=$projdir/model/$major|" "$PROJ_FILE"
	sed -i "s|^ttdir=.*|ttdir=$projdir/tt/$major|" "$PROJ_FILE"
	sed -i "s|^psdmdir=.*|psdmdir=$projdir/psdm/$major.$minor.$patch|" "$PROJ_FILE"
	sed -i "s|^tomostkdir=.*|tomostkdir=$projdir/psdm/$major.$minor.$patch|" "$PROJ_FILE"
	sed -i "s|^tomogathdir=.*|tomogathdir=$projdir/psdm/$major.$minor.$patch|" "$PROJ_FILE"
	sed -i "s|^tomodir=.*|tomodir=$projdir/tomo/$major.$minor.$patch|" "$PROJ_FILE"
}

func_exit() {
	echo "[>>>>>>>>>>>>>>Step 1: creating project<<<<<<<<<<<<<<]"
	func_create_dir
	echo " "

	echo "[>>>>>>>>>>>>>>Step 2: creating psdm script<<<<<<<<<<<<<<]"
	func_gen_segyread
	func_gen_raytracing
	func_gen_psdm
	func_gen_gath
	func_gen_stack
	echo " "

	echo "[>>>>>>>>>>>>>>Step 3: creating tomo script<<<<<<<<<<<<<<]"
	func_gen_readtomostk
	func_gen_readtomomodel
	func_gen_readtomogath
	func_gen_attrb
	func_gen_mask
	func_gen_autopicker
	func_gen_tomoinv
	echo " "

	echo "[>>>>>>>>>>>>>>Step 4: creating rtm script<<<<<<<<<<<<<<]"
	func_gen_segyread4rtm
	func_gen_wavelet4rtm
	func_gen_readmodel4rtm
	func_gen_run4rtm
	func_gen_stack4rtm
	func_gen_stackall4rtm
	func_gen_segyout4rtm
	echo " "
	exit 0
}

#-----------------------------------------------------#
#                       main                          #
#-----------------------------------------------------#

PROJ_FILE="proj.txt"

if [ ! -f "$PROJ_FILE" ]; then
	echo "proj.sh not found, creating a new one..."
	echo "#! /bin/csh" >> $PROJ_FILE
	echo " " >> $PROJ_FILE
	echo "projdir=null" >> $PROJ_FILE
	echo "major=null" >> $PROJ_FILE
	echo "minor=null" >> $PROJ_FILE
	echo "patch=null" >> $PROJ_FILE
	echo "dimension=3" >> $PROJ_FILE
	echo "Point3=null" >> $PROJ_FILE
	echo "vel=null" >> $PROJ_FILE
	echo "qvel=null" >> $PROJ_FILE
	echo "dipx=null" >> $PROJ_FILE
	echo "dipy=null" >> $PROJ_FILE
	echo "eps=null" >> $PROJ_FILE
	echo "delta=null" >> $PROJ_FILE
	echo "data=null" >> $PROJ_FILE
	echo "rtmdata=null" >> $PROJ_FILE
	echo "tomostk=null" >> $PROJ_FILE
	echo "tomogath=null" >> $PROJ_FILE
	echo "tomogath_map=null" >> $PROJ_FILE
	echo "tomogath_size=null" >> $PROJ_FILE
	echo "tomogath_delta=null" >> $PROJ_FILE
	echo "tomogath_origin=null" >> $PROJ_FILE
	echo "datum=null" >> $PROJ_FILE
	echo "bottom=null" >> $PROJ_FILE
	echo "offsetstart=null" >> $PROJ_FILE
	echo "offsetinterval=null" >> $PROJ_FILE
	echo "offsettotal=null" >> $PROJ_FILE
	echo "fx=null" >> $PROJ_FILE
	echo "ex=null" >> $PROJ_FILE
	echo "dx=null" >> $PROJ_FILE
	echo "fy=null" >> $PROJ_FILE
	echo "ey=null" >> $PROJ_FILE
	echo "dy=null" >> $PROJ_FILE
	echo "fz=null" >> $PROJ_FILE
	echo "ez=null" >> $PROJ_FILE
	echo "dz=null" >> $PROJ_FILE
	echo "aperturex=null" >> $PROJ_FILE
	echo "aperturey=null" >> $PROJ_FILE
	echo "hostfile=clsgpu_host01-20" >> $PROJ_FILE
	echo "softdir=/hwdata/24ydz3d/test/" >> $PROJ_FILE
	echo "tomopick=6" >> $PROJ_FILE
	echo "#--------------------------------------------#" >> $PROJ_FILE
	echo "# !!! DO NOT MODIFY                          #" >> $PROJ_FILE
	echo "#--------------------------------------------#" >> $PROJ_FILE
	echo "datadir=null" >> $PROJ_FILE
	echo "modeldir=null" >> $PROJ_FILE
	echo "ttdir=null" >> $PROJ_FILE
	echo "psdmdir=null" >> $PROJ_FILE
	echo "tomostkdir=null" >> $PROJ_FILE
	echo "tomogathdir=null" >> $PROJ_FILE
	echo "tomodir=null" >> $PROJ_FILE
fi

mkdir -p proj_backup
major=$(grep "^major" "$PROJ_FILE" | cut -d= -f2)
minor=$(grep "^minor" "$PROJ_FILE" | cut -d= -f2)
patch=$(grep "^patch" "$PROJ_FILE" | cut -d= -f2)
BACKUP="${PROJ_FILE}_${major}.${minor}.${patch}_bak_$(date +%Y%m%d_%H%M%S)"

cp "${PROJ_FILE}" "./proj_backup/$BACKUP"

func_script_header

cat "$PROJ_FILE"

echo " "
default="y"
read -p "Do you want to continue to create this project(y/n) [default: $default]: " yn
yn=${yn:-$default}
if [[ "$yn" == "y" || "$yn" == "Y" ]]; then
	func_exit
fi



