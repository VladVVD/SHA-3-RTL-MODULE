# Hardware SHA-3-256 Accelerator on PYNQ-Z2 (Zynq-7000)

![SystemVerilog](https://img.shields.io/badge/Language-SystemVerilog-blue.svg)
![Vivado](https://img.shields.io/badge/Tool-Xilinx_Vivado_2026.1-orange.svg)
![Vitis](https://img.shields.io/badge/Tool-Xilinx_Vitis-yellow.svg)
![FPGA](https://img.shields.io/badge/Target-PYNQ--Z2_(XC7Z020)-green.svg)
![AXI4](https://img.shields.io/badge/Interface-AXI4--Lite-lightgrey.svg)

## Overview
This repository contains a synthesizable RTL implementation of a **SHA-3-256 (Keccak)** cryptographic hardware accelerator, integrated into a Xilinx Zynq-7000 SoC (PYNQ-Z2 / XC7Z020). 

The project demonstrates an end-to-end FPGA hardware-software co-design workflow: from modular RTL design in SystemVerilog and simulation verification to logic synthesis, AXI4 system interconnect routing, and on-board bare-metal C execution with real-time hardware profiling.

## Architecture and System Design

The system is structurally divided into a high-speed cryptographic PL core and a processor-controlled SoC wrapper.

### 1. SHA-3 Cryptographic Core
The core performs a SHA-3-256 hash using a 1088-bit rate and 512-bit capacity, built around a robust FSM. The Keccak-f[1600] permutation is realized by recycling a single combinatorial hardware round module across exactly 24 calculation rounds, balancing high clock frequency with manageable resource utilization.
* **`sha_3_256.sv`**: The top-level interface and controller. It handles 64-bit word ingestion, byte-level padding based on `last_byte_cnt`, and constructs the final 256-bit `hash_out` through endianness swapping.
* **`keccak_core.sv`**: The FSM running the 24-round Keccak engine (`INIT`, `CALC`, `DONE`).
* **`keccak_round.sv`**: Modular, synthesizable implementations of standard Keccak step mappings: Theta, Rho, Pi, Chi, and Iota.
* **`keccak_package.sv`**: Defines the 5x5x64-bit state matrix array and stores hardcoded Round Constants (`RC`) and `RHO_OFFSET` values.

### 2. AXI4 System Integration (SoC Block Design)
To expose the PL accelerator to the ARM Cortex-A9 Processing System (PS), the peripheral is wrapped in a custom IP block (`keccak_ip_0`) connected via an AXI4 interconnect (`design_1.bd`).
* **Memory-Mapped Registers:** The PS writes the message data blocks and assertion control flags directly to the core's address space.
* **AXI Timer IP (`axi_timer_0`):** Integrated directly into the PL fabric at 100 MHz to provide cycle-accurate hardware profiling without ARM CPU cache or OS latency artifacts.

---
> **System Architecture Block Design**
> 
> ![Block Design](images/design_1.png)
---

## On-Board Hardware Validation & Benchmarking

The accelerator was deployed and tested on the physical **PYNQ-Z2** board using a bare-metal C driver developed in Xilinx Vitis. The software validates the hardware and logs execution metrics over a UART terminal.

* **Functional Validation:** The hardware successfully hashes data, outputting valid SHA-3-256 ciphertexts (e.g., `A7FFC6F8 BF1ED766 51C14756 A061D662 F580FF4D E43B49FA 82D80A4B 80F8434A`).
* **Hardware Profiling:** A 10,000-block benchmark was executed. The average processing time per block is **1440 ns**, resulting in a real-world measured bandwidth of **~755 Mbit/s**.

---
> **Live Terminal Execution Log (PYNQ-Z2 UART)**
> 
> ![Hardware Validation Log](images/SHA3-256%20hardware%20test.png)
---

### Architectural Bottleneck Analysis (Theory vs. Reality)
An analysis of the system uncovers the performance gap between pure FPGA core computational throughput and effective SoC bandwidth.

For a SHA-3-256 implementation, the standard chunk size (rate) is 1088 bits.

$$ \text{Theoretical Core Throughput} = \frac{1088 \text{ bits}}{24 \text{ cycles} \times 10^{-8} \text{ s}} \approx 4.53 \text{ Gbps} $$

* **Pure Hardware Latency (24 cycles / 240 ns):** The `keccak_core` encryption engine requires 24 cycles to permute a 1088-bit state matrix.
* **Bus I/O Overhead (120 cycles / 1,200 ns):** In AXI4-Lite, streaming 1088 bits of data into the core by sequential 64-bit word writes requires significant I/O time. From the total 1440 ns (144 cycles) consumed per hash in the benchmark, PS-to-PL boundary crossing takes **~83%** of the execution time, capping the system throughput at **~755 Mbps**.
* **Architectural Conclusion:** To unlock the full 4.5+ Gbps capacity of the core, the architecture must transition from memory-mapped AXI4-Lite to an **AXI4-Stream** interface utilizing DMA, allowing burst transfers without processor bottlenecks.

## Implementation & Performance Results

The design was synthesized and implemented for the **Xilinx Zynq-7000 XC7Z020** SoC (Part: `xc7z020clg400-1`). The results demonstrate successful timing closure with moderate utilization.

| Metric | Result (XC7Z020) | Details |
| :--- | :--- | :--- |
| **Target Clock Frequency** | 100 MHz (10.000 ns period) | Driven by Zynq PS |
| **Setup WNS (Worst Negative Slack)** | **+0.268 ns** | Timing constraints met |
| **Hold WHS (Worst Hold Slack)** | **+0.073 ns** | Zero hold violations |
| **Total System LUTs** | **9,605** (~18.05% Utilization) | Includes core, timer, and AXI interconnect |
| **Total System Registers/FFs** | **4,214** (~3.96% Utilization) | Complete PL system footprint |
| **Total On-Chip Power** | **1.6 W** | PS7: 1.256 W (86%), PL Logic/Signals: ~0.174 W |
| **Theoretical HW Throughput** | **~4.53 Gbps** | 1088 bits / 24 PL cycles @ 100 MHz |
| **Effective System Throughput** | **~755 Mbps** | Real on-board measurement via AXI Timer |
| **Total System Latency per Hash** | **1,440 ns** (144 PL cycles) | Includes AXI4-Lite PS-PL read/write overhead |

## Build & Run Instructions

### 1. Hardware Reconstruction (Vivado)
1. Open Xilinx Vivado and create a new project targeting the **PYNQ-Z2** board (`xc7z020clg400-1`).
2. Add all SystemVerilog sources from the core repository (`sha_3_256.sv`, `keccak_core.sv`, `keccak_round.sv`, `keccak_package.sv`).
3. To regenerate the SoC diagram, open the TCL Console and source the exported design script:
   ```tcl
   source keccak.tcl
   ```
4. Run **Synthesis**, **Implementation**, and click **Generate Bitstream**.
5. Export the hardware platform for software development: `File > Export > Export Hardware` (ensure **Include bitstream** is checked).

### 2. Software Validation (Vitis IDE / Bare-Metal C)
1. Launch **Xilinx Vitis IDE** and set the workspace to your project directory.
2. Create a new **Platform Project** using the exported hardware archive (`.xsa`).
3. Create a new **Application Project** (standalone) targeting the ARM Cortex-A9 processor.
4. Import the bare-metal C application sources containing the SHA-3 test vectors.
5. Connect the PYNQ-Z2 board via USB-UART and PROG/JTAG, ensure boot jumpers are in **JTAG mode**, and power on.
6. Open a serial terminal connected to the board's COM port at **115200 baud**.
7. Right-click the C application project and select `Run As > Launch on Hardware`. 
8. Verify that the hashing sequence passes and prints the benchmark metrics to the terminal.
