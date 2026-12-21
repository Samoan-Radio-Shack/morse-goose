// The tests: the Java version's MorseConverterTest cases and more, the tones' samples and timing, a render
// through the audio module's offline mixer, and the command line's output, errors and exit codes. None plays
// sound. Exits 1 if any fails.
//
//   goose run morse_tests.goose

import std;
import os;
import audio;
import src.converter;
import src.player;
import src.command;

var run_count = 0;
var failed = 0;

fn check(ok: bool, name: u8[:]) {
    run_count++;
    if !ok {
        failed++;
        write_stderr(str("not ok ", run_count, " - ", name, "\n"));
    }
}

fn same(got: u8[:], expected: u8[:], name: u8[:]) {
    check(got == expected, name);
    if got != expected { write_stderr(str("#   got:      ", got, "\n#   expected: ", expected, "\n")); }
}

fn enc(text: u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    let err = encode(text, out);
    if err.len > 0 { return str("<", err, ">"); }
    return out;
}

fn dec(morse: u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    let err = decode(morse, out);
    if err.len > 0 { return str("<", err, ">"); }
    return out;
}

fn converter_tests() {
    same(enc("A"), ".-", "a single letter");
    same(enc("SOS"), "... --- ...", "a word");
    same(enc("HI THERE"), ".... .. / - .... . .-. .", "words are split by \" / \"");
    same(enc("a"), ".-", "lower case is the same as upper");
    same(enc("123"), ".---- ..--- ...--", "digits");
    same(enc("."), ".-.-.-", "punctuation");
    same(enc("  two\t\n words  "), "- .-- --- / .-- --- .-. -.. ...", "any whitespace between words is one break");
    same(enc("Hello #World"), "<Unsupported character: '#' (position 1 in word \"#WORLD\").>",
         "an unsupported character is refused, naming where it is");
    same(enc("AB#"), "<Unsupported character: '#' (position 3 in word \"AB#\").>", "positions count from 1");
    same(enc("aéb#"), "<Unsupported character: 'é' (position 2 in word \"AéB#\").>",
         "a character outside ASCII is one character, named as typed");
    same(enc("   "), "<Input text must not be empty.>", "blank text is refused");
    same(enc(""), "<Input text must not be empty.>", "empty text is refused");

    same(dec(".-"), "A", "a single code");
    same(dec("... --- ..."), "SOS", "a word in Morse");
    same(dec(".... .. / - .... . .-. ."), "HI THERE", "words in Morse");
    same(dec(".---- ..--- ...--"), "123", "digits in Morse");
    same(dec("  ...   ---   ...  /  ..  "), "SOS I", "extra spaces in Morse are ignored");
    same(dec("..---."), "<Unknown Morse sequence: '..---.'.>", "an unknown code is refused");
    same(dec("... x"), "<Unknown Morse sequence: 'x'.>", "anything else is an unknown code");
    same(dec(""), "<Input Morse code must not be empty.>", "empty Morse is refused");

    same(dec(enc("HELLO WORLD")), "HELLO WORLD", "a round trip");
    same(dec(enc("MEETING AT 3PM")), "MEETING AT 3PM", "a round trip with digits");

    check(morse_table.len == 45, "all 45 characters have a code");
    var all: u8[>..] = [];
    for &e in morse_table {
        all.push(e.ch);
        var n = 0;
        for &f in morse_table { if f.code == e.code { n++; } }
        check(n == 1, str("no other character shares ", e.code));
        same(dec(e.code), str(slice_of(e.ch)), str(slice_of(e.ch), " round-trips"));
    }
    same(all, "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,?!-/@()", "the table's characters");
    same(enc("@0)"), ".--.-. ----- -.--.-", "the international codes the Java version uses");
}

fn slice_of(c: u8) -> u8[>..] {
    var s: u8[>..] = [];
    s.push(c);
    return s;
}

fn samples(ms: i64) -> i64 { 44100 * ms / 1000 }

fn peak(xs: f32[:]) -> f64 {
    var p = 0.0;
    for x in xs { if abs(x as f64) > p { p = abs(x as f64); } }
    return p;
}

fn player_tests() {
    check(tone_samples(".").len == samples(60), "a dot is 60 ms");
    check(tone_samples("-").len == samples(180), "a dash is 180 ms");
    check(tone_samples("..").len == 3 * samples(60), "symbols in a letter are 60 ms apart");
    check(tone_samples(". .").len == 2 * samples(60) + samples(180), "letters are 180 ms apart");
    check(tone_samples(". / .").len == 2 * samples(60) + samples(420), "words are 420 ms apart");

    let dot = tone_samples(".");
    let p = peak(dot);
    check(p > 0.488 && p <= 0.5, "a tone peaks at half of full scale");
    // It fades in and out over 10 ms, so its first and last millisecond (44 samples) stay under a tenth of its
    // peak. Without the fade they'd reach it: a 700 Hz cycle is 63 samples.
    check(peak(dot[..44]) < 0.05, "a tone fades in, so it doesn't click");
    check(peak(dot[dot.len - 44..]) < 0.05, "and fades out");
    var crossings = 0;
    for i in 1..dot.len { if (dot[i] < 0.0) != (dot[i - 1] < 0.0) { crossings++; } }
    check(abs(crossings - 84) <= 3, "the tone is 700 Hz: 84 sign changes in 60 ms");

    let gap = tone_samples(". .");
    check(peak(gap[samples(60)..samples(60) + samples(180)]) == 0.0, "a gap is silent");

    // Through the audio module's offline mixer, with no device: what's mixed is the tone.
    guard audio::open_offline(44100) else { check(false, str("the offline mixer opens: ", audio::error())); return; }
    defer audio::close();
    let sound = audio::create_sound(dot, 44100);
    check(sound.id != 0, "the audio module takes the samples");
    let voice = audio::play(sound);
    var mixed: f32[>..] = [];
    mixed.push_n(0.0, 2 * dot.len);
    check(audio::render(mixed), "and mixes them");
    var close = true;
    for i in dot.len { if abs((mixed[2 * i] - dot[i]) as f64) > 0.001 { close = false; } }
    check(close, "into the same tone, on the left channel");
    check(!audio::playing(voice), "and the voice ends with the tone");
}

// Runs the command, filling out, err and played (the Morse it was asked to play, "|" between), and returns its code.
fn run_with(args: const u8[:][:], out: u8[>..]&, err: u8[>..]&, played: u8[>..]&) -> i32 {
    out = [];
    err = [];
    played = [];
    return run(args, out, err) {
        if played.len > 0 { played.push('|'); }
        played.append(it);
    };
}

fn run_err(args: const u8[:][:]) -> u8[>..] {
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var played: u8[>..] = [];
    run_with(args, out, err, played);
    return err;
}

fn run_code(args: const u8[:][:]) -> i32 {
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var played: u8[>..] = [];
    return run_with(args, out, err, played);
}

fn no_input(args: const u8[:][:]) {
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var played: u8[>..] = [];
    let code = run_with(args, out, err, played);
    check(code == 1, str(args, ": no input fails"));
    same(err, "ERROR: No input provided.\n", str(args, ": saying so"));
    same(out, "", str(args, ": printing nothing on stdout"));
}

fn help(args: const u8[:][:]) {
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var played: u8[>..] = [];
    let code = run_with(args, out, err, played);
    check(code == 0, str(args, ": help succeeds"));
    check(starts_with(out, "╔══"), str(args, ": and prints the help"));
    check(find(out, "USAGE:\n  morse <command> [options] <input>\n") >= 0, str(args, ": with the usage"));
    check(find(out, "  A-Z, 0-9, and punctuation: . , ? ! - / @ ( )\n") >= 0, str(args, ": and the characters"));
    same(err, "", str(args, ": and nothing on stderr"));
}

fn command_tests() {
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    var played: u8[>..] = [];
    var code = run_with(["encode", "Hello", "World"], out, err, played);
    check(code == 0, "encode succeeds");
    same(out, """
        ┌─ Input (Text) ────────────────────────────────────────
        │  Hello World
        ├─ Output (Morse) ──────────────────────────────────────
        │  .... . .-.. .-.. --- / .-- --- .-. .-.. -..
        └────────────────────────────────────────────────────────

        """, "and prints the Java version's frame, the words joined");
    same(err, "", "with nothing on stderr");
    same(played, "", "and plays nothing");

    code = run_with(["DECODE", "--", "---", ".-.", "...", ".", "--play"], out, err, played);
    check(code == 0, "the command is not case-sensitive");
    same(out, """
        ┌─ Input (Morse) ───────────────────────────────────────
        │  -- --- .-. ... .
        ├─ Output (Text) ───────────────────────────────────────
        │  MORSE
        └────────────────────────────────────────────────────────

        ♪ Playing Morse tones...
        ♪ Done.

        """, "decode prints the text, and --play says it plays");
    same(played, "-- --- .-. ... .", "playing the input as typed");

    code = run_with(["encode", "--play", "SOS"], out, err, played);
    same(played, "... --- ...", "--play anywhere after the command plays the Morse");

    code = run_with(["decode", "..---.", "--play"], out, err, played);
    check(code == 1, "an unknown code fails");
    same(out, "", "printing nothing on stdout");
    same(err, "ERROR: Unknown Morse sequence: '..---.'.\n", "and naming the code");
    same(played, "", "and playing nothing");
    same(run_err(["encode", "Hello", "#World"]), "ERROR: Unsupported character: '#' (position 1 in word \"#WORLD\").\n",
         "an unsupported character fails, naming it");

    let none: const u8[:][>..] = [];
    code = run_with(none, out, err, played);
    check(code == 1, "no command fails");
    same(err, "ERROR: No command specified.\n", "saying so");
    same(out, "Run with --help for usage information.\n", "and pointing at --help");

    code = run_with(["translate", "x"], out, err, played);
    check(code == 1, "an unknown command fails");
    same(err, "ERROR: Unknown command: 'translate'. Expected 'encode' or 'decode'.\n", "naming the two there are");
    same(run_err(["Translate"]), "ERROR: Unknown command: 'Translate'. Expected 'encode' or 'decode'.\n",
         "as it was typed");

    code = run_with(["GUI"], out, err, played);
    check(code == 1, "gui fails");
    same(err, "ERROR: morse-goose has no GUI. Use 'encode' or 'decode'.\n", "saying there is no GUI");

    no_input(["encode"]);
    no_input(["encode", "--play"]);
    no_input(["decode", "   "]);

    code = run_with(["encode", "--PLAY", "x"], out, err, played);
    check(code == 0, "options are matched exactly: --PLAY is input");
    check(find(out, "│  -....- -....- .--. .-.. .- -.-- / -..-\n") >= 0, "and encoded");
    same(played, "", "and nothing plays");
    check(run_code(["-H"]) == 1, "-H isn't -h");

    help(["--help"]);
    help(["-h"]);
    help(["encode", "--help", "x"]);
    help(["decode", "x", "--help"]);

    // Every rule line is 56 characters, the last 57.
    code = run_with(["encode", "x"], out, err, played);
    each_split(out, '\n') {
        if it.len > 0 && !starts_with(it, "│") {
            check(char_count(it) == (if starts_with(it, "└") { 57 } else { 56 }), str("width of ", it));
        }
    };
}

fn main() {
    converter_tests();
    player_tests();
    command_tests();
    print(run_count, " tests, ", failed, " failed");
    exit(if failed == 0 { 0 } else { 1 });
}
