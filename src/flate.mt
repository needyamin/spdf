// flate.mt — Content-stream compression helpers for spdf.
//
// PDF stream objects support FlateDecode, which is exactly the zlib format
// (2-byte 0x78 0x9C header + raw DEFLATE data + Adler-32). This module wraps
// the language builtins so callers never confuse zlib with raw deflate.

/// Maximum character code accepted in compressible input. spdf v0.1.0
/// supports Latin-1 text, so anything above 255 cannot round-trip cleanly
/// through base-14 font streams.
const MAX_CODE: int = 255;

/// Compress a string into zlib-format bytes suitable for a PDF stream with
/// /Filter /FlateDecode. Rejects empty input and characters outside the
/// Latin-1 range so the result always round-trips through flate_decompress.
public fn flate_compress(s: string) {
    let t = string(s);
    if len(t) == 0 {
        return err("cannot compress empty string");
    }
    let i = 0;
    while i < len(t) {
        let code = ord(t.slice(i, i + 1));
        if code > MAX_CODE {
            return err("cannot compress non-Latin-1 character at position " + string(i)
                + " (code " + string(code) + "): spdf v0.1.0 supports Latin-1 text only");
        }
        i += 1;
    }
    return ok(zlib_compress(t));
}

/// Decompress zlib-format bytes produced by flate_compress back into text.
/// The built-in inflate() expects raw DEFLATE data, so the 2-byte zlib
/// header is verified and stripped first.
public fn flate_decompress(b) {
    if b.len() < 2 {
        return err("too short to be zlib data");
    }
    let lst = b.to_list();
    if lst[0] != 120 or lst[1] != 156 {
        return err("missing zlib header (expected 0x78 0x9C)");
    }
    let raw = inflate(bytes(lst.slice(2)));
    if raw.is_err() {
        return err("inflate failed: " + string(raw.unwrap_err()));
    }
    return ok(raw.unwrap().utf8());
}

/// Compressed length in bytes of `b` (e.g. to compute a stream /Length).
public fn flate_len(b) -> int {
    return b.len();
}
