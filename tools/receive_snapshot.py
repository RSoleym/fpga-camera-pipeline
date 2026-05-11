import argparse
import serial
import time
from pathlib import Path

FRAME_WIDTH = 320
FRAME_HEIGHT = 240
BYTES_PER_PIXEL = 2
TOTAL_BYTES = FRAME_WIDTH * FRAME_HEIGHT * BYTES_PER_PIXEL


def read_exact(ser, total_bytes, first_byte_timeout=60, stall_timeout=10):
    data = bytearray()
    start_time = time.time()
    last_byte_time = None

    print("Waiting for first UART byte...")

    while len(data) < total_bytes:
        chunk = ser.read(min(4096, total_bytes - len(data)))

        if chunk:
            data.extend(chunk)
            last_byte_time = time.time()
            print(f"\rReceived {len(data)} / {total_bytes} bytes", end="", flush=True)

        else:
            now = time.time()

            if len(data) == 0:
                if now - start_time > first_byte_timeout:
                    print("\nTimed out waiting for first byte.")
                    break

            else:
                if now - last_byte_time > stall_timeout:
                    print("\nTimed out because UART data stopped.")
                    break

    print()
    return bytes(data)


def rgb444_to_rgb888(raw_data):
    pixels = bytearray()

    for i in range(0, len(raw_data), 2):
        byte_1 = raw_data[i]
        byte_2 = raw_data[i + 1]

        red_4 = byte_1 & 0x0F
        green_4 = (byte_2 >> 4) & 0x0F
        blue_4 = byte_2 & 0x0F

        red_8 = (red_4 << 4) | red_4
        green_8 = (green_4 << 4) | green_4
        blue_8 = (blue_4 << 4) | blue_4

        pixels.extend([red_8, green_8, blue_8])

    return bytes(pixels)


def save_ppm(output_path, rgb_data):
    header = f"P6\n{FRAME_WIDTH} {FRAME_HEIGHT}\n255\n".encode("ascii")

    with open(output_path, "wb") as f:
        f.write(header)
        f.write(rgb_data)


def main():
    parser = argparse.ArgumentParser(description="Receive FPGA camera snapshot over UART.")
    parser.add_argument("port", help="Serial port, example: COM5 on Windows or /dev/ttyUSB0 on Linux")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--out", default="snapshot.ppm")
    args = parser.parse_args()

    output_path = Path(args.out)

    print(f"Opening {args.port} at {args.baud} baud...")
    ser = serial.Serial(args.port, args.baud, timeout=0.25)

    time.sleep(1)
    ser.reset_input_buffer()

    print("Ready.")
    input("Press Enter here, then press btnU on the FPGA...")

    raw_data = read_exact(ser, TOTAL_BYTES)
    ser.close()

    if len(raw_data) != TOTAL_BYTES:
        print(f"Only received {len(raw_data)} bytes. Expected {TOTAL_BYTES}. Image not saved.")
        return

    rgb_data = rgb444_to_rgb888(raw_data)
    save_ppm(output_path, rgb_data)

    print(f"Saved image to: {output_path.resolve()}")


if __name__ == "__main__":
    main()
