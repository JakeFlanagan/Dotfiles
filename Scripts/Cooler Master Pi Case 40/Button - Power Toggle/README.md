# Pi Case 40 - Power Button Script

A minimal power button handler for the **Cooler Master Pi Case 40** on Raspberry Pi 4, without using Cooler Master's Pi-Tool software.

## How it works

The Pi Case 40 button shorts **GPIO3 (pin 5)** to **GND (pin 6)** when pressed. GPIO3 has two behaviours:

| Action | Result |
|---|---|
| Hold 3 seconds (while running) | Clean shutdown to halt |
| Press (while halted) | Powers back on and boots |

The power-on behaviour is a hardware feature of GPIO3 on the Pi. No script or configuration required for that half. This script handles the shutdown side.

## Requirements

- Raspberry Pi 4
- Cooler Master Pi Case 40
- Raspberry Pi OS (Bookworm or later)
- `python3-gpiozero` (installed automatically by `install.sh`)

## Install

```bash
bash <(curl -s https://raw.githubusercontent.com/JakeFlanagan/Scripts/main/Cooler%20Master%20Pi%20Case%2040/Button%20-%20Power%20Toggle/install.sh)
```

That's it. The script installs to `/usr/local/bin/power-button.py` and runs as a systemd service on every boot.

## Manual install

If you'd prefer to do it yourself:

```bash
sudo apt install python3-gpiozero -y
sudo cp power-button.py /usr/local/bin/power-button.py
sudo chmod +x /usr/local/bin/power-button.py
sudo cp power-button.service /etc/systemd/system/power-button.service
sudo systemctl daemon-reload
sudo systemctl enable power-button
sudo systemctl start power-button
```

## Check it's running

```bash
sudo systemctl status power-button
```

## Files

| File | Purpose |
|---|---|
| `power-button.py` | Main script, watches GPIO3 and triggers shutdown on hold |
| `power-button.service` | Systemd service, starts the script on boot |
| `install.sh` | Installs dependencies, copies files, enables the service |
