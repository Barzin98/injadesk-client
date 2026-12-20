//! Readable, high-entropy remote connection password generator (Spec §5.1).
//!
//! Standard format: `AA123 - BB456` (e.g. `HM128 - GR569`)
//! - Two 5-character segments separated by ` - `
//! - Each segment: 2 unambiguous uppercase ASCII letters (excluding `I`, `L`, `O`) + 3 digits (`0-9`)
//! - Keyspace: 23^4 * 10^6 = 279,841,000,000 (~280 billion combinations, ~38 bits + strict host/server rate limits)

use hbb_common::sodiumoxide::randombytes::randombytes;

/// 23 unambiguous uppercase letters (omitting visually confusable `I`, `L`, `O`).
const UNAMBIGUOUS_LETTERS: &[u8] = b"ABCDEFGHJKMNPQRSTUVWXYZ";
const DIGITS: &[u8] = b"0123456789";

fn sample_unbiased(alphabet: &[u8]) -> char {
    let n = alphabet.len() as u16;
    let limit = (256u16 / n) * n;
    loop {
        let b = randombytes(1)[0] as u16;
        if b < limit {
            return alphabet[(b % n) as usize] as char;
        }
    }
}

fn generate_segment() -> String {
    let mut seg = String::with_capacity(5);
    seg.push(sample_unbiased(UNAMBIGUOUS_LETTERS));
    seg.push(sample_unbiased(UNAMBIGUOUS_LETTERS));
    seg.push(sample_unbiased(DIGITS));
    seg.push(sample_unbiased(DIGITS));
    seg.push(sample_unbiased(DIGITS));
    seg
}

/// Generates a fresh CSPRNG-backed remote password in `HM128 - GR569` format.
pub fn generate_remote_password() -> String {
    format!("{} - {}", generate_segment(), generate_segment())
}

/// Normalizes user-typed temporary password input by uppercasing ASCII letters,
/// converting Persian/Arabic digits, and canonicalizing the separator to `" - "`.
pub fn normalize_remote_password(input: &str) -> String {
    let mut compact = String::with_capacity(10);
    for ch in input.chars() {
        match ch {
            'a'..='z' => compact.push(ch.to_ascii_uppercase()),
            'A'..='Z' | '0'..='9' => compact.push(ch),
            '\u{06F0}'..='\u{06F9}' => {
                let d = (ch as u32) - 0x06F0;
                compact.push(char::from(b'0' + d as u8));
            }
            '\u{0660}'..='\u{0669}' => {
                let d = (ch as u32) - 0x0660;
                compact.push(char::from(b'0' + d as u8));
            }
            ' ' | '-' | '_' => {}
            _ => compact.push(ch),
        }
    }
    if compact.len() == 10 {
        format!("{} - {}", &compact[..5], &compact[5..])
    } else {
        input.trim().to_owned()
    }
}

/// Returns true if a string strictly conforms to InjaDesk's `AA123 - BB456` password format.
pub fn is_valid_remote_password_format(pw: &str) -> bool {
    let bytes = pw.as_bytes();
    if bytes.len() != 13 || &bytes[5..8] != b" - " {
        return false;
    }
    let check_seg = |s: &[u8]| {
        UNAMBIGUOUS_LETTERS.contains(&s[0])
            && UNAMBIGUOUS_LETTERS.contains(&s[1])
            && s[2].is_ascii_digit()
            && s[3].is_ascii_digit()
            && s[4].is_ascii_digit()
    };
    check_seg(&bytes[0..5]) && check_seg(&bytes[8..13])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generates_valid_unambiguous_passwords() {
        for _ in 0..64 {
            let pw = generate_remote_password();
            assert!(is_valid_remote_password_format(&pw), "bad format: {pw}");
            assert!(!pw.contains('O') && !pw.contains('I') && !pw.contains('L'));
        }
    }

    #[test]
    fn normalizes_flexible_user_input() {
        assert_eq!(normalize_remote_password("hm128gr569"), "HM128 - GR569");
        assert_eq!(normalize_remote_password("hm۱۲۸-gr۵۶۹"), "HM128 - GR569");
        assert_eq!(normalize_remote_password("HM128 - GR569"), "HM128 - GR569");
    }
}
