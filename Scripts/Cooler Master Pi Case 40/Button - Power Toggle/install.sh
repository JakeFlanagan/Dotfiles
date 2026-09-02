#!/bin/bash

set -e

echo "Installing Pi Case 40 Power Button Handler..."

# Check running as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root: sudo bash install.sh"
  exit 1
fi

# Install dependency
echo "Installing python3-gpiozero..."
apt install -y python3-gpiozero

# Copy script
echo "Copying power-button.py to /usr/local/bin/..."
cp power-button.py /usr/local/bin/power-button.py
chmod +x /usr/local/bin/power-button.py

# Copy and enable systemd service
echo "Installing systemd service..."
cp power-button.service /etc/systemd/system/power-button.service
systemctl daemon-reload
systemctl enable power-button
systemctl start power-button

echo ""
echo "Done. Power button is active."
echo "  Hold 3 seconds: clean shutdown"
echo "  Press when off: boots back up (GPIO3 hardware, no script needed)"
