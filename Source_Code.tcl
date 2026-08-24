#!/usr/bin/tclsh

# ###################################################
# Netlist Calculation Capacitance Project 
# Open Source Project 
# Last Revised at AUG 26 --- Author -- Ahmed Khairat
# ###################################################


#####################################################
# TASK 1 -- Extraxt Max Cap according to each cell
#####################################################

set fread [open lib/NangateOpenCellLibrary_typical.lib r]
set extract_info [dict create]
set first_pattern {^\s\scell\s\((.*[^)\s])\)}
set first_found 0
set second_pattern {max_capacitance\s+:\s+([0-9.]+)}


while {[gets $fread strline] >= 0} {
    if { $first_found == 0 } {
        if {[regexp $first_pattern $strline full_match cell_name]} {
            set first_found 1
        }    
    } else {
        if {[regexp $second_pattern $strline full_match cap]} {
            dict set extract_info $cell_name $cap
            set first_found 0
        }
    }
       
}
close $fread

# puts $extract_info

#####################################################
# TASK 2 -- Calculate Series/Parallel Capacitance
#####################################################

proc Calc_Cap { f args } {
    if {$f=="p"} {
        set i 0.0
        foreach arg $args {
            set i [expr {$arg + $i} ]
            set C_equivalent $i
        }
    } elseif {$f=="s"} {
        set i 0.0
        foreach arg $args {
            if {$arg == 0} {
                puts "We ignore Zero Capacitance(s)"
                continue
            } 
            set i [expr {$i + (1.0 / $arg)}]    
        }
        set C_equivalent [ expr {1.0 / $i} ]

    } else {
        puts "Please enter the flag with (s) for series or (p) for parallel"
        exit
        
    }
    return $C_equivalent
}

# puts [Calc_Cap s 1 2 2]
# puts [Calc_Cap p 1 2 2]
# puts [Calc_Cap x 1 0 3]


#####################################################
# TASK 3 -- Extracting the paths from a Netlist
#####################################################

#----------------------------------------------------
# 1. Parse the netlist file
#----------------------------------------------------

# We need to get :
#----------------------------------------------------
# 1- list of instances
# 2- dictionary of instance - cell
# 3- dictionary of instance - pins


# Creating our databse 
set instance_list [list]
set cell_of_instance [dict create]
set pins_of_instance [dict create]

proc parse_netlist {file_path} {
    global instance_list cell_of_instance pins_of_instance

    set fread [open $file_path r]
    while {[gets $fread strline] >=0 } {

        # Trim the spaces at the start of any line
        set strline [string trim $strline]

        # skip empty lines , comments , input/output lines , module/end module line
        if { $strline == "" \
        || [string match "module*" $strline]\
        || [string match "input*" $strline] \
        || [string match "output*" $strline]\
        || [string match "endmodule*" $strline]\
        || [string match "//*" $strline]} {
            continue
        }

        set pattern {^(\w+)\s+(i_.*)\s+\((.*)\)\s*;}
        if {[regexp $pattern $strline full_match cell instance pins]} {

            lappend instance_list $instance
            dict set cell_of_instance $instance $cell
            dict set pins_of_instance $instance $pins
    
        }

    }
close $fread

}

# Parsing Check 
# Now we have list of instances dict for 
# [instance : cell] and [instance : pins]
#----------------------------------------------------
parse_netlist ./netlist/demo_parallel.syn.v
# puts $instance_list
# puts $cell_of_instance
# puts $pins_of_instance


#----------------------------------------------------
# 2. Link Wire > Gate and Gate > Wire
#----------------------------------------------------

# Steps taken :
# 1] First we will take the pins and categorize them into input vs output pins
# 2] Then we will make 2 dictionaries to see gate inputs and gate outputs (gate -> wire)
# 3] Then we will make a dictionary to link wire with gate (wire -> gate)

# Creating our database :

set gate_inputs [dict create]
set gate_outputs [dict create]
set wire_to_gate [dict create]

proc link_w_g {} {
    global pins_of_instance gate_inputs gate_outputs wire_to_gate

    foreach instance [dict keys $pins_of_instance] {
        set pins_string [dict get $pins_of_instance $instance]
        # puts $pins_string
        # Now, after having a pin string for each instance, we need to slice this string into pin(wire) pair so having .A(A) individually for example.

        set pattern {\.(\w+)\(([^)]+)\)}
        set matches [regexp -all -inline $pattern $pins_string]

        foreach {full_match pin_name wire_name} $matches {
            if {$pin_name == "ZN"} {
            dict lappend gate_outputs $instance $wire_name
            } else {
            dict lappend gate_inputs $instance $wire_name
            dict lappend wire_to_gate $wire_name $instance
            }
        }

    } 
   
}

link_w_g

# puts "gate_inputs_dict: $gate_inputs"
# puts "gate_outputs_dict: $gate_outputs"
# puts "wire_to_gate_dict: $wire_to_gate"


#####################################################
# TASK 4 -- Integrating the 3 stages
#####################################################

#----------------------------------------------------
# 1. Parse Arguments and setup the inputs
#----------------------------------------------------


set start_wire  ""
set end_wire  ""
set top_module ""

for {set i 0} {$i < [llength $argv]} {incr i} {

    # Now i is zero
    # option variable takes -path 
    set option [lindex $argv $i]
    if {$option == "-path"} {

        # Now i will be set to 1
        # path_arg variable = A:B
        incr i 
        set path_arg [lindex $argv $i]

        set path_split [split $path_arg ":"]
        set start_wire [lindex $path_split 0]
        set end_wire [lindex $path_split 1]

    } elseif {$option == "-top" || $option == "-top:"} {

        # Now i is set to 2 because an incr occurs inside the for loop
        # we need to incr i again to get the name of the top module
        # so i will be 3
        # module will be name of the given module
        incr i
        set top_module [lindex $argv $i]

    }   
}

if {$start_wire == "" || $end_wire == "" } {
    puts "Error: Please enter the path you need "
} elseif {$top_module == ""} {
    puts "Error: Please enter the top module"
}

#----------------------------------------------------
# 2. Path Finder and Cap calculations 
#----------------------------------------------------

set current_wire $start_wire
set series_caps [list]
set path_formula_cells [list]
set path_formula_caps  [list]

while {$current_wire != $end_wire} {

    if {![dict exists $wire_to_gate $current_wire]} {
        puts "Error: Wire '$current_wire' does not connect forward."
        exit
    }

    set driven_instances [dict get $wire_to_gate $current_wire]

    # --- CASE 1: Multiple gates driven (Parallel Stage) ---
    if {[llength $driven_instances] > 1} {
        
        set stage_cells [list]
        set stage_caps  [list]

        foreach instance $driven_instances {
            set cell [dict get $cell_of_instance $instance]
            set cap  [dict get $extract_info $cell]
            lappend stage_cells $cell
            lappend stage_caps  $cap
        }

        # Calculate parallel equivalent for this stage
        set p_cap_val [Calc_Cap p {*}$stage_caps]
        lappend series_caps $p_cap_val

        # Build strings: P(cell1, cell2) and P(cap1, cap2)
        lappend path_formula_cells "P([join $stage_cells {, }])"
        lappend path_formula_caps  "P([join $stage_caps {, }])"

        # Advance to next wire using output of first instance
        set first_inst [lindex $driven_instances 0]
        set current_wire [dict get $gate_outputs $first_inst]

    # --- CASE 2: Single gate driven (Series Stage) ---
    } else {

        set instance [lindex $driven_instances 0]
        set cell     [dict get $cell_of_instance $instance]
        set cap_val  [dict get $extract_info $cell]

        lappend series_caps $cap_val
        lappend path_formula_cells $cell
        lappend path_formula_caps  $cap_val

        # Advance to next wire
        set current_wire [dict get $gate_outputs $instance]
    }
}

# Calculate final total capacitance across all series stages
if {[llength $series_caps] > 1} {
    set total_cap_val [Calc_Cap s {*}$series_caps]
    set full_cells_string "S([join $path_formula_cells {, }])"
    set full_caps_string  "S([join $path_formula_caps {, }])"
} else {
    set total_cap_val [lindex $series_caps 0]
    set full_cells_string [lindex $path_formula_cells 0]
    set full_caps_string  [lindex $path_formula_caps 0]
}

#----------------------------------------------------
# 3. Output Messages 
#----------------------------------------------------
puts ""
puts "-------------------------------------------------"
puts "               Final Summary Block               "
puts "-------------------------------------------------"
puts "1. The path you entered is: $start_wire : $end_wire"
puts "2. Cells Passed by and Topology: $full_cells_string"
puts "3. Capacitance Formula: $full_caps_string"
puts "4. Total Capacitance is: $total_cap_val"
puts "-------------------------------------------------"