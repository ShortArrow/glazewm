use std::str::FromStr;

use serde::{Deserialize, Deserializer, Serialize};

#[derive(Debug, Clone, Serialize)]
pub struct Color {
  pub r: u8,
  pub g: u8,
  pub b: u8,
  pub a: u8,
}

impl Color {
  #[must_use]
  #[allow(clippy::missing_panics_doc)]
  pub fn to_bgr(&self) -> u32 {
    let bgr = format!("{:02x}{:02x}{:02x}", self.b, self.g, self.r);
    // SAFETY: An invalid hex value is unrepresentable.
    u32::from_str_radix(&bgr, 16).unwrap()
  }
}

impl FromStr for Color {
  type Err = crate::ParseError;

  fn from_str(unparsed: &str) -> Result<Self, crate::ParseError> {
    let mut chars = unparsed.chars();

    if chars.next() != Some('#') {
      return Err(crate::ParseError::Color(unparsed.to_string()));
    }

    let invalid = || crate::ParseError::Color(unparsed.to_string());

    // `get` returns `None` for a range that splits a multibyte
    // character, where indexing would panic.
    let parse_hex = |range: std::ops::Range<usize>| {
      unparsed
        .get(range)
        .and_then(|slice| u8::from_str_radix(slice, 16).ok())
        .ok_or_else(invalid)
    };

    let a = match unparsed.len() {
      9 => parse_hex(7..9)?,
      7 => 255,
      _ => return Err(invalid()),
    };

    let r = parse_hex(1..3)?;
    let g = parse_hex(3..5)?;
    let b = parse_hex(5..7)?;

    Ok(Self { r, g, b, a })
  }
}

/// Deserialize a `Color` from either a string or a struct.
impl<'de> Deserialize<'de> for Color {
  fn deserialize<D>(deserializer: D) -> Result<Self, D::Error>
  where
    D: Deserializer<'de>,
  {
    #[derive(Deserialize)]
    #[serde(untagged)]
    enum ColorDe {
      Struct { r: u8, g: u8, b: u8, a: u8 },
      String(String),
    }

    match ColorDe::deserialize(deserializer)? {
      ColorDe::Struct { r, g, b, a } => Ok(Self { r, g, b, a }),
      ColorDe::String(str) => {
        Self::from_str(&str).map_err(serde::de::Error::custom)
      }
    }
  }
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn parses_six_and_eight_digit_colors() {
    let c = Color::from_str("#8dbcff").unwrap();
    assert_eq!((c.r, c.g, c.b, c.a), (0x8d, 0xbc, 0xff, 255));
    let c = Color::from_str("#8dbcff80").unwrap();
    assert_eq!(c.a, 0x80);
  }

  #[test]
  fn rejects_wrong_lengths_without_panicking() {
    for s in ["#", "#f", "#ff", "#fff", "#ffff", "#fffff", "#fffffff"] {
      assert!(Color::from_str(s).is_err(), "{s}");
    }
  }

  #[test]
  fn rejects_multibyte_characters_without_panicking() {
    for s in ["#aéaéa", "#ffffé", "#ééé"] {
      assert!(Color::from_str(s).is_err(), "{s}");
    }
  }
}
