from gpiozero import Button
from signal import pause
import subprocess

button = Button(3, hold_time=3)

def on_held():
    subprocess.run(['sudo', 'shutdown', '-h', 'now'])

button.when_held = on_held

pause()
