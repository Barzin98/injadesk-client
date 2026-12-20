//! Damm checksum algorithm, Persian/Arabic digit normalization, 2-digit ID formatting,
//! and anti-round-number filter for InjaDesk 10-digit numeric IDs (Spec §4.1 & §13.1).
//!
//! Uses the standard H. Michael Damm (2004) totally anti-symmetric quasigroup of order 10,
//! catching 100% of single-digit typos and 100% of adjacent transposition errors locally
//! in the client before hitting the server (Tick #1 of Dual Checkmark).

const DAMM_TABLE: [[u8; 10]; 10] = [
    [0, 3, 1, 7, 5, 9, 8, 6, 4, 2],
    [7, 0, 9, 2, 1, 5, 4, 8, 6, 3],
    [4, 2, 0, 6, 8, 7, 1, 3, 5, 9],
    [1, 7, 5, 0, 9, 8, 3, 4, 2, 6],
    [6, 1, 2, 3, 0, 4, 5, 9, 7, 8],
    [3, 6, 7, 4, 2, 0, 9, 5, 8, 1],
    [5, 8, 6, 9, 7, 2, 0, 1, 3, 4],
    [8, 9, 4, 5, 3, 6, 2, 0, 1, 7],
    [9, 4, 3, 8, 6, 1, 7, 2, 0, 5],
    [2, 5, 8, 1, 4, 3, 6, 7, 9, 0],
];

/// Converts Persian (`۰-۹`) and Arabic-Indic (`٠-٩`) digits to ASCII `0-9`
/// and strips whitespace, hyphens, and zero-width characters.
pub fn normalize_digits(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for ch in input.chars() {
        match ch {
            '0'..='9' => out.push(ch),
            '\u{06F0}'..='\u{06F9}' => {
                let d = (ch as u32) - 0x06F0;
                out.push(char::from(b'0' + d as u8));
            }
            '\u{0660}'..='\u{0669}' => {
                let d = (ch as u32) - 0x0660;
                out.push(char::from(b'0' + d as u8));
            }
            ' ' | '-' | '_' | '\u{200C}' | '\u{200F}' | '\u{200E}' => {}
            _ => {
                // Non-digit character invalidates a purely numeric ID
                out.push(ch);
            }
        }
    }
    out
}

/// Computes the Damm check digit for a 9-digit numeric prefix.
pub fn compute_check_digit(prefix_9: &str) -> Option<char> {
    let norm = normalize_digits(prefix_9);
    if norm.len() != 9 || !norm.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let mut interim: usize = 0;
    for b in norm.bytes() {
        interim = DAMM_TABLE[interim][(b - b'0') as usize] as usize;
    }
    Some(char::from(b'0' + interim as u8))
}

/// Validates a 10-digit InjaDesk numeric ID locally using the Damm checksum.
/// Free IDs never start with `0` (first digit `1..=9`).
pub fn validate_10_digit_id(raw: &str) -> bool {
    let norm = normalize_digits(raw);
    if norm.len() != 10 || !norm.bytes().all(|b| b.is_ascii_digit()) {
        return false;
    }
    if norm.as_bytes()[0] == b'0' {
        return false;
    }
    let mut interim: usize = 0;
    for b in norm.bytes() {
        interim = DAMM_TABLE[interim][(b - b'0') as usize] as usize;
    }
    interim == 0
}

/// Validates either a standard 10-digit Damm-checked ID OR a paid short vanity ID (5, 6, or 7 digits).
pub fn is_structurally_valid_numeric_target(raw: &str) -> bool {
    let norm = normalize_digits(raw);
    if !norm.bytes().all(|b| b.is_ascii_digit()) {
        return false;
    }
    match norm.len() {
        10 => validate_10_digit_id(&norm),
        5 | 6 | 7 => norm.as_bytes()[0] != b'0',
        _ => false,
    }
}

/// Formats a numeric ID in 2-digit groups separated by single spaces (Spec §4.1):
/// e.g. `"2532709643"` -> `"25 32 70 96 43"`.
pub fn format_grouped_id(raw: &str) -> String {
    let norm = normalize_digits(raw);
    if !norm.bytes().all(|b| b.is_ascii_digit()) || norm.is_empty() {
        return raw.trim().to_owned();
    }
    let bytes = norm.as_bytes();
    let mut out = String::with_capacity(bytes.len() + bytes.len() / 2);
    for (i, chunk) in bytes.chunks(2).enumerate() {
        if i > 0 {
            out.push(' ');
        }
        out.push_str(std::str::from_utf8(chunk).unwrap_or_default());
    }
    out
}

/// Returns true if a 10-digit ID looks "round / easy-to-memorize" and must be locked for paid tiers.
pub fn is_round_or_vanity_id(raw: &str) -> bool {
    let norm = normalize_digits(raw);
    if norm.len() != 10 || !norm.bytes().all(|b| b.is_ascii_digit()) {
        return true;
    }
    let b = norm.as_bytes();

    // 1. Any 3 identical consecutive digits (e.g. 777, 000)
    for w in b.windows(3) {
        if w[0] == w[1] && w[1] == w[2] {
            return true;
        }
    }

    // 2. Any 4-digit ascending or descending run (e.g. 1234, 9876)
    for w in b.windows(4) {
        let asc = w[1] == w[0].wrapping_add(1)
            && w[2] == w[1].wrapping_add(1)
            && w[3] == w[2].wrapping_add(1);
        let desc = w[0] == w[1].wrapping_add(1)
            && w[1] == w[2].wrapping_add(1)
            && w[2] == w[3].wrapping_add(1);
        if asc || desc {
            return true;
        }
    }

    // 3. Palindrome or mirrored halves (e.g. 1234554321 or 1234512345)
    if (0..5).all(|i| b[i] == b[9 - i]) || b[0..5] == b[5..10] {
        return true;
    }

    // 4. Too few distinct digits (<= 4 unique digits across 10 positions) or any digit repeated >= 4 times
    let mut counts = [0u8; 10];
    let mut unique = 0u8;
    for &ch in b {
        let idx = (ch - b'0') as usize;
        if counts[idx] == 0 {
            unique += 1;
        }
        counts[idx] += 1;
        if counts[idx] >= 4 {
            return true;
        }
    }
    if unique <= 4 {
        return true;
    }

    // 5. Repeated adjacent 2-digit pair (e.g. 25 25 .. or ending in 00 / 10 / 20 / 50 pairs repeated)
    let pairs: Vec<&[u8]> = b.chunks(2).collect();
    for w in pairs.windows(2) {
        if w[0] == w[1] {
            return true;
        }
    }

    // 6. Ends with "00" (classic round Iranian number feel)
    if b[8] == b'0' && b[9] == b'0' {
        return true;
    }

    false
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn damm_catches_all_single_digit_and_adjacent_transposition_errors() {
        let prefix = "253270964";
        let check = compute_check_digit(prefix).unwrap();
        let valid = format!("{prefix}{check}");
        assert!(validate_10_digit_id(&valid));

        let bytes = valid.as_bytes();
        // Every single-digit mutation must fail
        for i in 0..10 {
            for d in b'0'..=b'9' {
                if d == bytes[i] {
                    continue;
                }
                let mut mutated = bytes.to_vec();
                mutated[i] = d;
                let s = String::from_utf8(mutated).unwrap();
                assert!(!validate_10_digit_id(&s), "single-digit error missed: {}", s);
            }
        }

        // Every adjacent transposition must fail
        for i in 0..9 {
            if bytes[i] == bytes[i + 1] {
                continue;
            }
            let mut swapped = bytes.to_vec();
            swapped.swap(i, i + 1);
            let s = String::from_utf8(swapped).unwrap();
            assert!(
                !validate_10_digit_id(&s),
                "adjacent transposition missed: {}",
                s
            );
        }
    }

    #[test]
    fn formats_two_digit_groups_and_persian_digits() {
        let check = compute_check_digit("253270964").unwrap();
        let valid = format!("253270964{check}");
        let grouped = format_grouped_id(&valid);
        assert_eq!(grouped.len(), 14); // 10 digits + 4 spaces
        assert_eq!(&grouped[..12], "25 32 70 96 ");

        // Persian digits + spaces normalize cleanly
        let persian: String = grouped
            .chars()
            .map(|c| {
                if c.is_ascii_digit() {
                    char::from_u32(0x06F0 + (c as u32 - '0' as u32)).unwrap()
                } else {
                    c
                }
            })
            .collect();
        assert!(validate_10_digit_id(&persian));
    }

    #[test]
    fn detects_round_and_vanity_numbers() {
        assert!(is_round_or_vanity_id("1111111111"));
        assert!(is_round_or_vanity_id("2534567891")); // 4567 sequential
        assert!(is_round_or_vanity_id("2525709643")); // repeated pair 25 25
        assert!(is_round_or_vanity_id("2532709600")); // ends with 00
        assert!(is_round_or_vanity_id("1234554321")); // palindrome
        assert!(!is_round_or_vanity_id("2538709641"));
    }
}
