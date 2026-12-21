// Converts text to Morse code and back, with the Java version's table: the international codes for A to Z,
// 0 to 9 and . , ? ! - / @ ( ). Text is UTF-8 bytes. Each function appends its result to `out` and returns
// "" on success, or the message saying why it can't, leaving `out` as it was.

import std;

struct Code { ch: u8, code: const u8[:] }

let morse_table = [
    // Letters
    Code { 'A', ".-" }, Code { 'B', "-..." }, Code { 'C', "-.-." }, Code { 'D', "-.." },
    Code { 'E', "." }, Code { 'F', "..-." }, Code { 'G', "--." }, Code { 'H', "...." },
    Code { 'I', ".." }, Code { 'J', ".---" }, Code { 'K', "-.-" }, Code { 'L', ".-.." },
    Code { 'M', "--" }, Code { 'N', "-." }, Code { 'O', "---" }, Code { 'P', ".--." },
    Code { 'Q', "--.-" }, Code { 'R', ".-." }, Code { 'S', "..." }, Code { 'T', "-" },
    Code { 'U', "..-" }, Code { 'V', "...-" }, Code { 'W', ".--" }, Code { 'X', "-..-" },
    Code { 'Y', "-.--" }, Code { 'Z', "--.." },
    // Digits
    Code { '0', "-----" }, Code { '1', ".----" }, Code { '2', "..---" }, Code { '3', "...--" },
    Code { '4', "....-" }, Code { '5', "....." }, Code { '6', "-...." }, Code { '7', "--..." },
    Code { '8', "---.." }, Code { '9', "----." },
    // Punctuation
    Code { '.', ".-.-.-" }, Code { ',', "--..--" }, Code { '?', "..--.." }, Code { '!', "-.-.--" },
    Code { '-', "-....-" }, Code { '/', "-..-." }, Code { '@', ".--.-." }, Code { '(', "-.--." },
    Code { ')', "-.--.-" },
];

// A character's code, if it has one, from its UTF-8 bytes. Only some one-byte characters do.
fn code_of(ch: u8[:]) -> const u8[:], bool {
    if ch.len != 1 { return "", false; }
    for &e in morse_table { if e.ch == ch[0] { return e.code, true; } }
    return "", false;
}

// The character a code stands for, if any.
fn char_of(code: u8[:]) -> u8, bool {
    for &e in morse_table { if e.code == code { return e.ch, true; } }
    return 0, false;
}

// How many bytes the UTF-8 character starting with this byte takes: 1 for ASCII and for a stray byte.
fn utf8_length(lead: u8) -> i64 {
    if lead >= 0xF0 && lead < 0xF8 { return 4; }
    if lead >= 0xE0 { if lead < 0xF0 { return 3; } }
    if lead >= 0xC0 { if lead < 0xE0 { return 2; } }
    return 1;
}

// Upper-cases a to z, all the table needs, in place.
fn upper_ascii(s: u8[:]) {
    for &c in s { if c >= 'a' && c <= 'z' { c = c - 'a' + 'A'; } }
}

// Each letter's code with a space between, and " / " between words. Lower case encodes as upper case.
fn encode(text: u8[:], out: u8[>..]&) -> u8[>..] {
    let trimmed = trim(text);
    if trimmed.len == 0 { return str("Input text must not be empty."); }
    var upper: u8[>..] = [];
    upper.append(trimmed);
    upper_ascii(upper);
    var result: u8[>..] = [];
    var w = 0;
    for word in words(upper) {
        if w > 0 { result.append(" / "); }
        w++;
        var i = 0;
        var position = 0;
        while i < word.len {
            let n = min(utf8_length(word[i]), word.len - i);
            position++;
            let code, ok = code_of(word[i..i + n]);
            if !ok {
                return str("Unsupported character: '", word[i..i + n], "' (position ", position, " in word \"", word, "\").");
            }
            if position > 1 { result.push(' '); }
            result.append(code);
            i += n;
        }
    }
    out.append(result);
    return [];
}

// The text of Morse code with one space between codes and " / " between words. Extra spaces are ignored.
fn decode(morse: u8[:], out: u8[>..]&) -> u8[>..] {
    let trimmed = trim(morse);
    if trimmed.len == 0 { return str("Input Morse code must not be empty."); }
    // Every run of two or more spaces becomes one.
    var normalised: u8[>..] = [];
    for c, i in trimmed {
        if c == ' ' && i > 0 && trimmed[i - 1] == ' ' { continue; }
        normalised.push(c);
    }
    var result: u8[>..] = [];
    var w = 0;
    for word in split(normalised, " / ") {
        if w > 0 { result.push(' '); }
        w++;
        for code in split(trim(word), ' ') {
            if code.len == 0 { continue; }
            let ch, ok = char_of(code);
            if !ok {
                return str("Unknown Morse sequence: '", code, "'.");
            }
            result.push(ch);
        }
    }
    out.append(result);
    return [];
}
