#!/usr/bin/env python3
"""A stand-in for whisper.cpp's `whisper-cli -m MODEL -l de -nt -np -f FILE.wav`: checks the arguments and the WAV
file (16 kHz, mono, 16 bits, at least a quarter of a second) and prints a sentence as the recognized text."""
import sys, wave

args = sys.argv[1:]
def value(flag):
    return args[args.index(flag) + 1]

assert open(value("-m"), "rb").read(4) == b"lmgg", "not a model"
assert value("-l") == "de" and "-nt" in args and "-np" in args, args
w = wave.open(value("-f"))
assert (w.getframerate(), w.getnchannels(), w.getsampwidth()) == (16000, 1, 2), w.getparams()
assert w.getnframes() >= 4000, w.getnframes()
print(f"[{w.getnframes() / 16000:.1f} s]", file=sys.stderr)
print("")
print(" Erinnere mich morgen um neun an den Zahnarzt.")
print(" [BLANK_AUDIO]")
