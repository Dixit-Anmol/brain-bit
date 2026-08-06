import socket
import json
import random
import time

HOST = "127.0.0.1"
PORT = 15333

markers = ["S1", "S2", "TARGET", "RESPONSE", "ARTIFACT", "REST"]

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

print(f"Sending random markers to {HOST}:{PORT}")
try:
    trial = 0
    while True:
        trial += 1
        marker = random.choice(markers)

        # Plain text marker also works:
        # payload = marker.encode("utf-8")

        # JSON marker gives more detail in events.csv:
        payload = json.dumps({
            "marker": marker,
            "trial": trial,
            "rt_ms": random.randint(250, 900),
            "source": "python_test"
        }).encode("utf-8")

        sock.sendto(payload, (HOST, PORT))
        print(f"sent {marker} trial={trial}")

        time.sleep(random.uniform(0.7, 2.5))

except KeyboardInterrupt:
    print("\nstopped")
finally:
    sock.close()
