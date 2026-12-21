# morse-goose

Converts text to Morse code and back from the command line, and can play it as tones. It's a port of [morse](https://github.com/Samoan-Radio-Shack/morse) to [Goose](https://github.com/aardappel/goose), aardappel's memory-safe systems language, without the GUI. It builds on macOS, Linux and Windows.

```
$ ./morse encode "Hello World"
┌─ Input (Text) ────────────────────────────────────────
│  Hello World
├─ Output (Morse) ──────────────────────────────────────
│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..
└────────────────────────────────────────────────────────
```

## Build it

Install Goose v2026.6 from its [releases](https://github.com/aardappel/goose/releases/tag/v2026.6), and put the folder holding `goose` on your `PATH`. Building needs a C compiler: the Xcode command-line tools on macOS, gcc or clang on Linux, and Visual Studio's or clang on Windows. Then:

```bash
goose build morse.goose
```

That builds `morse` (`morse.exe` on Windows) beside `morse.goose`.

## Run it

```bash
./morse encode "Hello World"
./morse decode ".... . .-.. .-.. --- / .-- --- .-. .-.. -.."
./morse encode --play "SOS"
./morse --help
```

`goose run morse.goose -- encode "Hello World"` runs it without building, in Goose's own process.

`.` is a dot and `-` a dash, one space separates letters, and ` / ` separates words. It knows A to Z in either case, 0 to 9, and `. , ? ! - / @ ( )`. [SPEC.md](SPEC.md) has every rule, and every error message.

## Sound

`--play` plays a 700 Hz tone at about 20 words a minute, through Goose's `audio` module, which uses SDL3. With no audio device, it prints a warning and skips the sound.

## Tests

```bash
goose run morse_tests.goose
```

They cover the conversion, the tones, which they also mix through the `audio` module's offline mixer, and the command line. CI runs them on macOS, Ubuntu and Windows. None plays sound.

## License

MIT, as [morse](https://github.com/Samoan-Radio-Shack/morse) is. See [LICENSE](LICENSE).
