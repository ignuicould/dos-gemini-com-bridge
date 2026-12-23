import os, sys, serial

port, path, dos_name = sys.argv[1], sys.argv[2], sys.argv[3].upper()
size = os.path.getsize(path)

with serial.Serial(port, baudrate=9600, bytesize=8, parity="N", stopbits=1, timeout=2) as ser:
    ser.write(f"FILE {dos_name} {size}\r".encode("ascii"))
    with open(path, "rb") as f:
        while True:
            chunk = f.read(256)
            if not chunk:
                break
            ser.write(chunk)
            ser.flush()
print(f"Sent {dos_name} ({size} bytes)")
