# RTL

This folder contains the SystemVerilog RTL for the camera project.

Main sections:

- `full_camera/`: final full camera design with FIFO tear management, Sobel mode, snapshot export, and VGA output
- `frame_buffer/`: direct single-framebuffer comparison design
- `fifo_to_frame_buffer/`: FIFO-assisted framebuffer comparison design used for architecture comparison

The comparison folders are kept separate so the direct framebuffer and FIFO-assisted designs can be verified against each other without mixing top-level logic.
