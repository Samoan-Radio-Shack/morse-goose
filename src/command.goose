// The command line: `morse encode|decode [--play] <input>`, as the Java version has it, without its GUI.

import std;
import src.converter;

let width = 56;

// The help, as the Java version prints it. A """ string ends without its last newline, which run adds.
let help = """
    ╔══════════════════════════════════════════════════╗
    ║           Morse Code Converter v1.0.0            ║
    ╚══════════════════════════════════════════════════╝

    USAGE:
      morse <command> [options] <input>

    COMMANDS:
      encode    Convert plain text to Morse code
      decode    Convert Morse code to plain text

    OPTIONS:
      --play    Play audio tones while printing output
      --help    Show this help message

    MORSE FORMAT:
      . = dot      - = dash
      (space)  = letter separator
      /        = word separator

    EXAMPLES:
      morse encode "Hello World"
      morse encode --play "SOS"
      morse decode "... --- ..."
      morse decode --play ".... . .-.. .-.. --- / .-- --- .-. .-.. -.."

    SUPPORTED CHARACTERS:
      A-Z, 0-9, and punctuation: . , ? ! - / @ ( )
    """;

// How many characters, not bytes, are in UTF-8 text.
fn char_count(s: u8[:]) -> i64 {
    var n = 0;
    for c in s { if (c & 0xC0) != 0x80 { n++; } }
    return n;
}

// A line filled with rules to the Java version's width, 56 characters, or 57 for the last, "└" and 56 rules.
fn rule(out: u8[>..]&, heading: u8[:]) {
    let w = if starts_with(heading, "└") { width + 1 } else { width };
    out.append(heading);
    for i in char_count(heading)..w { out.append("─"); }
    out.push('\n');
}

fn lowercase(s: u8[:]) -> u8[>..] {
    var lower: u8[>..] = [];
    lower.append(s);
    to_lower(lower);
    return lower;
}

// Runs the command with these arguments, a list of strings with the program's name left out, and returns its exit code. What goes to
// standard output is appended to `out`, and to standard error to `err`. F(morse) plays Morse code, once
// "Playing" is in `out`, and "Done" follows it.
fn run<F>(args, out: u8[>..]&, err: u8[>..]&) -> i32 {
    guard args.len > 0 else {
        err.append("ERROR: No command specified.\n");
        out.append("Run with --help for usage information.\n");
        return 1;
    }
    let first = args[0];
    if first == "--help" || first == "-h" { format(out, help, "\n"); return 0; }
    let command = lowercase(first);
    if command == "gui" {
        err.append("ERROR: morse-goose has no GUI. Use 'encode' or 'decode'.\n");
        return 1;
    }
    let encoding = command == "encode";
    if !encoding && command != "decode" {
        format(err, "ERROR: Unknown command: '", first, "'. Expected 'encode' or 'decode'.\n");
        return 1;
    }

    var wants_play = false;
    var joined: u8[>..] = [];
    var n = 0;
    for arg in args[1..] {
        if arg == "--play" { wants_play = true; continue; }
        if arg == "--help" { format(out, help, "\n"); return 0; }
        if n > 0 { joined.push(' '); }
        joined.append(arg);
        n++;
    }
    let input = trim(joined);
    guard input.len > 0 else { err.append("ERROR: No input provided.\n"); return 1; }

    var output: u8[>..] = [];
    let failure = if encoding { encode(input, output) } else { decode(input, output) };
    guard failure.len == 0 else { format(err, "ERROR: ", failure, "\n"); return 1; }

    rule(out, if encoding { "┌─ Input (Text) " } else { "┌─ Input (Morse) " });
    format(out, "│  ", input, "\n");
    rule(out, if encoding { "├─ Output (Morse) " } else { "├─ Output (Text) " });
    format(out, "│  ", output, "\n");
    rule(out, "└─");

    if wants_play {
        out.append("\n♪ Playing Morse tones...\n");
        if encoding { F(output); } else { F(input); }
        out.append("♪ Done.\n");
    }
    return 0;
}
