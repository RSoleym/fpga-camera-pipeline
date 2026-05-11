# Tools

This folder contains PC-side helper files.

Current tools:

- `receive_snapshot.py`: receives UART snapshot data from the FPGA and writes it to an image file
- `snapshot.ppm`: example captured/exported image output

The snapshot path is slower than VGA because it sends framebuffer data through UART, but it is useful for saving a frame from the FPGA to the PC.
