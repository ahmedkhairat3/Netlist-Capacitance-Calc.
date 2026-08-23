# Netlist Capacitance Tracing & Extraction Tool

An open-source **Tcl automation engine** for static timing analysis preparation and layout-aware capacitance estimation. This tool parses standard `.lib` timing libraries and structural Verilog netlists, traces user-defined signal paths (handling both series chains and parallel fan-outs), and calculates the final equivalent capacitance along any net-to-net path.

---

## Key Features

- **Standard Cell `.lib` Parsing:** Extracts `max_capacitance` definitions across library formats into runtime lookup dictionaries.
- **Capacitance Calculation Engine:** Implements algebraic reduction for both series ($\frac{1}{\sum 1/C}$) and parallel ($\sum C$) topologies.
- **Structural Netlist Ingestion:** Automatically builds forward and backward connectivity graphs (`wire_to_gate`, `gate_outputs`, and `cell_of_instance`).
- **Dynamic Topology Detection:** Recursively traces paths between any start and end pins, distinguishing between sequential series chains and parallel fan-out branches.
- **Symbolic & Numerical Reduction:** Generates both the topological hierarchy string (e.g., `S(P(AND2_X1, OR2_X1), AND2_X1, INV_X1)`) and its exact equivalent capacitance value in femtofarads ($\text{fF}$).

---

## System Architecture

```
┌──────────────────────────────────────────────┐
│  lib/NangateOpenCellLibrary_typical.lib      │
└──────────────────────┬───────────────────────┘
                       │
                       ▼
              [ Task 1: Lib Parser ]
                       │
                       ▼
            ( extract_info Dictionary )
                       │
                       │
┌──────────────────────┴───────────────────────┐
│  netlist/demo_parallel.syn.v                 │
└──────────────────────┬───────────────────────┘
                       │
                       ▼
            [ Task 3: Netlist Linker ]
             ├── wire_to_gate
             ├── gate_outputs
             └── cell_of_instance
                       │
                       │
┌──────────────────────┴───────────────────────┐       ┌───────────────────────────────┐
│  User CLI Input (-path "A:K" -top "example") │ ────► │  Task 2: Math Engine          │
└──────────────────────┬───────────────────────┘       │  (Calc_Cap 's' / 'p')         │
                       │                               └──────────────┬────────────────┘
                       ▼                                              │
         [ Task 4: Path Tracing & Traversal ] ◄───────────────────────┘
                       │
                       ▼
        [ Task 5: Formatted Summary Output ]
```

---

## Project Structure

```text
.
├── Source_Code.tcl
├── docs/
│   └── Project_README.pdf
├── lib/
│   └── NangateOpenCellLibrary_typical.lib
└── netlist/
    └── demo_parallel.syn.v
```

---

## Getting Started

### Prerequisites

Ensure you have a working Tcl shell installed:
```bash
# Ubuntu / Debian
sudo apt-get update && sudo apt-get install tcl

# RHEL / CentOS
sudo yum install tcl
```

### Usage

Run the script from the root directory by passing the target path (`StartWire:EndWire`) and the top module:

```bash
./Source_Code.tcl -path "A:K" -top "example"
```

---

---

## Author

- **Ahmed Khairat** – Electronics and Communication Engineer
- Main Track: Analog IC Design & EDA Automation
