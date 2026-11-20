set cur_dir [exec pwd]
# ../../CORE/CORE-R3.runs/synth_1/
puts "Current directory: $cur_dir"

# cd ../../../CORE/m2m-rom/
cd ../../../../CORE/m2m-rom/

exec bash ./make_rom.sh <@stdin >@stdout 2>@stderr
cd $cur_dir

