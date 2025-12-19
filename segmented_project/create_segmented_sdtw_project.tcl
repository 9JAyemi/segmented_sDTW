# ============================================================
#   Vivado Project Script: Segmented SquiggleFilter/sDTW
#   Creates project, adds RTL + TB, sets sim top
# ============================================================

# ---------- USER CONFIG ----------
set project_name        "segmented_sdtw"
set project_dir         "./vivado_project"
set rtl_dir             "./segmented_project/rtl"
set tb_dir              "./segmented_project/tb"
set tiny_dir            "./segmented_project/tb/tiny_examples"

set sim_top             "tb_segmented_sDTW"

# Create project directory
file mkdir $project_dir

# ---------- Create Project ----------
create_project $project_name $project_dir -part xc7a200tfbg484-1

# Change part above if you're using a different FPGA

# ---------- Add RTL Sources ----------
add_files -fileset sources_1 [glob -nocomplain "$rtl_dir/*.sv"]
add_files -fileset sources_1 [glob -nocomplain "$rtl_dir/*.vh"]

# ---------- Add Testbench Sources ----------
add_files -fileset sim_1 [glob -nocomplain "$tb_dir/*.sv"]

# Add tiny example text files as "simulation only" files
add_files -fileset sim_1 -norecurse "$tiny_dir/tiny_query.txt"
add_files -fileset sim_1 -norecurse "$tiny_dir/tiny_ref.txt"

# ---------- Set Simulation Top ----------
set_property top $sim_top [get_filesets sim_1]

# ---------- Compile Order (optional but recommended) ----------
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# ---------- Optional: Create Waveform Setup ----------
# Creates a basic WCFG if desired.
# You may edit this later from the GUI.

set wcfg_file "$project_dir/$project_name.wcfg"
create_wave_config $wcfg_file

# Add useful signals
add_wave -radix hex -pattern "tb_segmented_sDTW/*"

# ---------- Launch Simulator ----------
launch_simulation -simset sim_1 -mode behavioral

