// morse: converts text to Morse code and back, and can play it as tones.
// A command-line port of https://github.com/Samoan-Radio-Shack/morse.

import std;
import os;
import src.command;
import src.player;

extern fn morse_utf8_console();

fn main() {
    morse_utf8_console();
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var written = 0;
    let all = args();
    let code = run(all[1..], out, err) {
        // Show what's printed so far, then play.
        write_stdout(out[written..]);
        written = out.len;
        flush_stdout();
        play_morse(it);
    };
    write_stderr(err);
    write_stdout(out[written..]);
    flush_stdout();
    exit(code);
}
