# RISC-V SoC Safety and Fault Injection

## Project Overview

Safety-oriented extension of a 32-bit RV32I
five-stage pipelined RISC-V SoC with AXI4-Lite UART.

This project focuses on memory integrity,
hardware fault detection, fault injection,
and functional verification.

## Technologies

- SystemVerilog
- SystemVerilog Assertions (SVA)
- ModelSim SE-64
- Quartus Prime Lite 25.1
- Intel Cyclone V FPGA
- TimeQuest Static Timing Analysis

## Implemented Features

- Byte-level even parity protection
- Single-bit memory fault detection
- Parity-bit fault detection
- Corrupted memory read blocking
- Prevention of corrupted register writeback
- Memory recovery after rewriting
- Invalid and misaligned access rejection
- AXI4-Lite UART regression testing

## Architecture

The design extends an existing five-stage
RISC-V processor:

IF -> ID -> EX -> MEM -> WB

The protected data memory generates and stores
four parity bits per 32-bit memory word.

A parity error invalidates the affected load
and prevents corrupted register writeback.

## Verification Results

| Verification | Passed | Failed |
|---|---:|---:|
| Memory parity validation | 15 | 0 |
| SoC fault injection | 12 | 0 |
| UART regression | 6 | 0 |
| Total | 33 | 0 |

All 33 reported functional checks passed.

SVA checkers are included. Detailed assertion
execution statistics remain to be confirmed.

## FPGA Implementation

Target: Intel Cyclone V 5CGXFC7C6F23C6

| Metric | Original SoC | Protected SoC |
|---|---:|---:|
| ALMs | 6675 | 8172 |
| Registers | 9298 | 10345 |
| Logic utilization | 12% | 14% |

- Target clock frequency: 50 MHz
- Minimum reported Fmax: 63.24 MHz
- FPGA fitting: Successful
- Static timing analysis performed

## Repository Structure

- rtl/: SystemVerilog RTL modules
- tb/: Testbenches and SVA checkers
- program/: RISC-V memory initialization
- fpga/: Quartus project configuration
- reports/: FPGA implementation reports

## Limitations

- Parity detects odd numbers of bit errors
  within each protected byte.
- Parity does not provide automatic correction.
- Even numbers of bit errors in the same byte
  may remain undetected.
- Validation performed through simulation
  and FPGA implementation tools.
- No physical FPGA board validation.
- No ISO 26262 certification claimed.
- Portable Quartus configuration requires
  a final rebuild to confirm reproducibility.

## Original Project

This project is a safety-oriented extension of:

https://github.com/fatimazahraeidrissijaouzi-eng/RISC_V_Project

The original repository remains independent.

## Author

Fatima-Zahrae Idrissi Jaouzi

M.Sc. Student in Embedded Systems and Robotics
