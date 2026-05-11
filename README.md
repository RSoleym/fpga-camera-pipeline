# FPGA Camera Image-Processing Pipeline with FIFO Tear Management

This project implements an OV7670 camera pipeline on the Basys 3 FPGA. The design captures camera pixels, converts RGB565 data into RGB444, stores the image in a framebuffer, and outputs the result to VGA. It also includes a FIFO-assisted framebuffer write path with tear-management logic to reduce visible tearing without requiring a full double framebuffer.

## Why I Built This

I built this project to learn camera interfaces at the RTL level and to compare two real framebuffer architectures on a small FPGA:

1. **Single framebuffer only**: simpler and lower memory cost, but more exposed to tearing because VGA can read while the camera path writes.
2. **FIFO + framebuffer**: uses more RAM and control logic, but can buffer camera pixels and delay unsafe framebuffer writes to improve the displayed image.

The goal was not just to make the OV7670 show an image. The goal was to understand the tradeoffs between memory usage, display freshness, tearing, buffering, and verification.

## Hardware Platform

- FPGA board: Digilent Basys 3
- FPGA device: Xilinx Artix-7
- Camera: OV7670
- Display output: VGA
- Snapshot output: UART to PC
- Main display format: 320 × 240 camera frame scaled to 640 × 480 VGA
- Pixel format: RGB565 camera input converted to RGB444 framebuffer/display format
- Main clock domains:
  - Camera PCLK domain
  - 25 MHz VGA/framebuffer domain


## High-Level Architecture

```text
OV7670 Camera
    ↓
ov7670_capture
    ↓
rgb565_unpack
    ↓
camera_stream_packager
    ↓
async_fifo + async_fifo_ram
    ↓
fifo_stream_reader
    ↓
tear_management
    ↓
normal/sobel stream select
    ↓
stream_framebuffer_writer
    ↓
framebuffer_stream
    ↓
framebuffer_reader
    ↓
VGA Output
```

The framebuffer is also used by `snapshot_capture.sv` to export a captured image through `uart_tx.sv`.

## Repository Structure

```text
constraints/                 Board constraints and pin mapping files

docs/                        Screenshots, verification result images, and demo artifacts

rtl/full_camera/             Main complete camera design with FIFO, Sobel mode, snapshot, UART, and VGA
rtl/frame_buffer/            Direct framebuffer comparison design
rtl/fifo_to_frame_buffer/    FIFO-assisted framebuffer comparison design

sim/tb/                      Small directed testbenches
sim/uvm/                     UVM environment for framebuffer vs FIFO architecture comparison

tools/                       PC-side helper scripts and snapshot output files
```

## Main Design Blocks

### `ov7670_capture.sv`
Captures raw camera bytes using `PCLK`, `VSYNC`, `HREF`, and the 8-bit OV7670 data bus. It outputs valid camera bytes and frame/line activity signals.

### `rgb565_unpack.sv`
Combines two camera bytes into one RGB565 pixel. This converts the byte stream into full pixel data for the rest of the pipeline.

### `camera_stream_packager.sv`
Packages camera pixels into a stream format with frame and line markers:

- `SOF`: start of frame
- `SOL`: start of line
- `EOL`: end of line
- `skip`: invalid/skipped pixel marker

### `async_fifo.sv` and `async_fifo_ram.sv`
Implements the async FIFO between the camera clock domain and the VGA/framebuffer clock domain.

The FIFO is split into two parts:

- `async_fifo.sv`: pointer logic, CDC synchronizers, full/empty detection, overflow/underflow flags, and level tracking
- `async_fifo_ram.sv`: BRAM-friendly RAM storage

This split helps Vivado infer real block RAM instead of trying to map the FIFO memory into registers/LUTs.

### `tear_management.sv`
Controls when FIFO stream pixels are allowed to write into the framebuffer. It compares the current write position against the VGA read position and delays unsafe writes when needed.

The goal is not to stop VGA timing. VGA continues scanning normally. Instead, the design delays framebuffer writes so new camera pixels are written at safer times.

### `sobel_window_3x3.sv`, `sobel_core.sv`, and `sobel_stream_align.sv`
Implements a Sobel edge-detection mode. The Sobel path forms a 3 × 3 pixel window, calculates edge pixels, aligns the processed stream, and writes the processed result into the same framebuffer.

### `stream_framebuffer_writer.sv`
Writes managed stream pixels into the framebuffer in frame order. The write address only advances when a valid managed pixel is accepted.

### `framebuffer_stream.sv`
Stores the current frame used by VGA output. The project uses one framebuffer because the Basys 3 does not have enough BRAM for a full double-buffered RGB444 320 × 240 design plus FIFO buffering.

### `framebuffer_reader.sv`
Reads framebuffer pixels and maps the 320 × 240 frame onto the 640 × 480 VGA output.

### `snapshot_capture.sv` and `uart_tx.sv`
Freezes framebuffer writes during snapshot export, reads the framebuffer, and transmits the captured image to a PC over UART.

## Tear-Management Approach

A direct single-framebuffer design can tear because the camera write path and VGA read path can access the same framebuffer while a frame is being updated.

A full double buffer would reduce tearing more cleanly, but it is too expensive for this Basys 3 memory budget. Instead, this project uses a FIFO-assisted write path.

The FIFO-assisted path:

1. Buffers camera pixels before framebuffer write
2. Tracks the current VGA read line
3. Tracks the current framebuffer write line
4. Delays unsafe writes when the write position is too close to the VGA read position
5. Releases writes when the position is safer or the FIFO level requires forward progress

This reduces visible tear severity while avoiding frame drops, overflow, and underflow in the tested configuration.

## Verification

The project includes SystemVerilog/UVM verification for comparing two architectures:

1. Direct framebuffer path
2. FIFO-assisted framebuffer path with tear management

The comparison test checks:

- Frame write counts
- Completed frames
- Storage mismatches
- Torn displayed VGA frames
- Tear severity
- Repeated/stale displayed frames
- Dropped frames
- FIFO overflow
- FIFO underflow
- Skip events

## Final 25-Frame Verification Result

The final 25-frame UVM comparison completed with no UVM errors or fatals.

```text
UVM_WARNING = 0
UVM_ERROR   = 0
UVM_FATAL   = 0
```

Storage sanity passed:

```text
buffer_writes = 1,920,000
fifo_writes   = 1,920,000

buffer_completed_frames = 25
fifo_completed_frames   = 25

buffer_mismatch = 0
fifo_mismatch   = 0

fifo_drop      = 0
fifo_overflow  = 0
fifo_underflow = 0
fifo_skip      = 0
```

Tear comparison:

```text
Direct framebuffer tear ratio = 9/25 = 36.00%
FIFO tear-management ratio    = 9/25 = 36.00%
```

The FIFO path did not reduce the number of torn VGA frames in this test, but it reduced the measured tear severity:

```text
Direct framebuffer tear severity = 21.07%
FIFO tear-management severity    = 14.13%

Severity reduction = 32.91%
```

Final result:

```text
The FIFO-assisted tear-management path maintained clean storage across 25 frames with 0 mismatches, 0 dropped frames, 0 overflow, and 0 underflow. Compared to the direct framebuffer path, it reduced measured tear severity by 32.91%, giving a cleaner visual output at the cost of some repeated display frames.
```

## FPGA Resource Notes

The Basys 3 has limited BRAM, so memory usage is a major design constraint.

Approximate memory cost:

```text
Framebuffer:
320 × 240 × 12 bits = 921,600 bits

15-bit FIFO:
2^15 × 16 bits = 524,288 bits

14-bit FIFO:
2^14 × 16 bits = 262,144 bits
```

A full double-buffered design would require two full framebuffers before adding FIFO or other memory structures, which is not practical for this design on Basys 3.

The final FPGA build should use a FIFO depth that fits the Basys 3 BRAM budget. The BRAM-friendly FIFO memory was moved into `async_fifo_ram.sv` so Vivado can infer block RAM correctly.

## Build Notes

Make sure both FIFO files are included in Vivado sources:

```text
async_fifo.sv
async_fifo_ram.sv
```

If Vivado reports BRAM over-utilization, reduce the FIFO depth:

```systemverilog
localparam int FIFO_ADDR_BITS = 14;
```

or remove other unused memory-heavy blocks.

If Vivado reports that `fifo_mem_reg` cannot be inferred as RAM, check that the BRAM-friendly `async_fifo_ram.sv` version is being used.

## Known Limitations

- The design uses one full framebuffer, not true double buffering, because a full double-buffered RGB444 320 × 240 design does not fit comfortably with the FIFO and other logic on Basys 3.
- The FIFO-assisted path reduced measured tear severity, but it did not reduce the torn-frame count in the final 25-frame UVM test.
- Tear management trades display freshness for cleaner output. Some displayed frames can repeat when the FIFO path delays unsafe writes.
- The FIFO depth must be tuned for the target FPGA. A 15-bit FIFO gives more buffering, but may exceed available BRAM depending on the full build.
- The OV7670 configuration and capture path are sensitive to clocking, SCCB timing, pin mapping, and reset/power-up timing.
- The UVM test measures architectural behaviour using controlled frame patterns. Real camera video can vary depending on lighting, sensor settings, and physical wiring quality.
- Snapshot export uses UART, so full-frame image transfer is slow compared to the live VGA display path.

## Current Status

Completed:

- OV7670 camera capture
- RGB565 byte assembly
- RGB444 framebuffer output
- VGA display path
- Async FIFO clock-domain crossing
- FIFO-assisted tear-management path
- Sobel edge-detection display mode
- UART framebuffer snapshot export
- BRAM-friendly FIFO memory split
- UVM comparison between direct framebuffer and FIFO-assisted paths
- 25-frame architecture comparison test
- FPGA demo video

## Key Result

The final tested design demonstrates a working FPGA camera pipeline with FIFO-assisted tear management. The FIFO path preserved correct frame storage and reduced measured tear severity by about one third compared to the direct framebuffer path, while staying within the practical constraints of a single-framebuffer Basys 3 implementation.
