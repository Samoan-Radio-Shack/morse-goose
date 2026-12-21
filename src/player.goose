// Plays Morse code as a 700 Hz tone at about 20 words a minute, through Goose's audio module (SDL3).

import std;
import math;
import os;
import audio;

let sample_rate = 44100;
let frequency = 700.0;
let amplitude = 0.5;
let dot_ms = 60;
let dash_ms = dot_ms * 3;
let symbol_gap_ms = dot_ms;
let letter_gap_ms = dot_ms * 3;
let word_gap_ms = dot_ms * 7;
let ramp_ms = 10;

fn samples_in(ms: i64) -> i64 { sample_rate * ms / 1000 }

// One tone, fading in over its first 10 ms and out over its last 10 ms, so it doesn't click.
fn append_tone(pcm: f32[>..]&, ms: i64) {
    let total = samples_in(ms);
    let ramp = samples_in(ramp_ms);
    for i in total {
        var envelope = 1.0;
        if i < ramp {
            envelope = i / (ramp as f64);
        } else if i > total - ramp {
            envelope = (total - i) / (ramp as f64);
        }
        pcm.push((amplitude * envelope * sin(TAU * frequency * i / sample_rate)) as f32);
    }
}

fn append_silence(pcm: f32[>..]&, ms: i64) {
    pcm.push_n(0.0, samples_in(ms));
}

// The Morse code's tones, as mono samples at 44.1 kHz.
fn tone_samples(morse: u8[:]) -> f32[>..] {
    var pcm: f32[>..] = [];
    var w = 0;
    for word in split(morse, " / ") {
        if w > 0 { append_silence(pcm, word_gap_ms); }
        w++;
        var l = 0;
        for letter in split(trim(word), ' ') {
            if l > 0 { append_silence(pcm, letter_gap_ms); }
            l++;
            for symbol, s in letter {
                if s > 0 { append_silence(pcm, symbol_gap_ms); }
                if symbol == '.' { append_tone(pcm, dot_ms); }
                else if symbol == '-' { append_tone(pcm, dash_ms); }
            }
        }
    }
    return pcm;
}

fn warn(message: u8[:]) {
    write_stderr(str("Warning: ", message, " --play will be skipped.\n"));
}

// Plays the Morse code and waits for it to end. With no way to play sound, it warns and returns false.
fn play_morse(morse: u8[:]) -> bool {
    guard audio::available() else { warn("Audio unavailable (no audio module)."); return false; }
    guard audio::open(sample_rate) else { warn(str("Audio unavailable (", audio::error(), ").")); return false; }
    defer audio::close();
    let pcm = tone_samples(morse);
    guard pcm.len > 0 else { return true; }
    let sound = audio::create_sound(pcm, sample_rate);
    guard sound.id != 0 else { warn(str("Audio unavailable (", audio::error(), ").")); return false; }
    let voice = audio::play(sound);
    guard voice.id != 0 else { warn(str("Audio unavailable (", audio::error(), ").")); return false; }
    while audio::playing(voice) { sleep_ms(5); }
    sleep_ms(100);   // the device's last buffer
    return true;
}
