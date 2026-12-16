import Foundation

/// Best-effort privacy masking for local snippets before display.
/// This does NOT guarantee complete redaction. Unusual formats, split or encoded values,
/// and new secret types may still get through. Treat the output as reduced-risk, not safe.
enum ContextGuard {
  private static let maxUTF16 = 100_000

  private static let rules: [(NSRegularExpression, String)] =
    ([
      // PEM private key blocks. If the END line is missing, mask to the end of the input.
      (
        #"-----BEGIN [A-Z0-9 ]{0,40}PRIVATE KEY-----(?:[\s\S]{0,16384}?-----END [A-Z0-9 ]{0,40}PRIVATE KEY-----|[\s\S]*)"#,
        "[REDACTED_PRIVATE_KEY]"
      ),
      // Credentials embedded in URLs: scheme://user:pass@host
      (#"(?i)\b([a-z][a-z0-9+.-]{1,20}://)[^\s:/@]{1,128}:[^\s/@]{1,256}@"#, "$1[REDACTED]@"),
      // JSON Web Tokens
      (
        #"\beyJ[A-Za-z0-9_-]{8,4096}\.[A-Za-z0-9_-]{8,4096}\.[A-Za-z0-9_-]{8,4096}"#,
        "[REDACTED_TOKEN]"
      ),
      // Well-known API key prefixes (OpenAI/Anthropic, Stripe, AWS, GitHub, Slack, Google, GitLab)
      (
        #"\b(?:sk-[A-Za-z0-9_-]{20,200}|(?:sk|pk|rk)_(?:live|test)_[A-Za-z0-9]{10,200}|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,255}|github_pat_[A-Za-z0-9_]{22,255}|xox[abprs]-[A-Za-z0-9-]{10,200}|AIza[0-9A-Za-z_-]{35}|glpat-[A-Za-z0-9_-]{20,64})"#,
        "[REDACTED_KEY]"
      ),
      // Authorization header schemes
      (#"(?i)\b(Bearer|Basic|Token)\s{1,3}[A-Za-z0-9._~+/=-]{8,4096}"#, "$1 [REDACTED]"),
      // Labelled credentials and sensitive tokens: key = value / key: "value"
      (
        #"(?i)\b(password|passwd|pwd|passphrase|secret|client[_-]?secret|api[_-]?key|access[_-]?key|secret[_-]?key|private[_-]?key|(?:access|auth|refresh|session|csrf)[_-]?token|session[_-]?id|token)(["']?\s{0,3}[:=]\s{0,3}["']?)[^\s"',;\[][^\s"',;]{0,511}"#,
        "$1$2[REDACTED]"
      ),
      // Card-like numbers: 13 to 19 digits, optionally separated by spaces or hyphens
      (#"\b\d(?:[ -]?\d){12,18}\b"#, "[REDACTED_CARD]"),
      // US SSN: same separator throughout, or none; skips invalid area/group/serial values
      (#"\b(?!000|666|9\d\d)\d{3}([- ]?)(?!00)\d{2}\1(?!0000)\d{4}\b"#, "[REDACTED_SSN]"),
      // Labelled account, routing and IBAN numbers
      (
        #"(?i)\b((?:account|acct|routing|iban)(?:\s{0,2}(?:number|num|no\.?|#))?\s{0,3}[:#=]?\s{0,3})[A-Z]{0,4}\d[\d -]{2,32}\d\b"#,
        "$1[REDACTED_ACCOUNT]"
      ),
    ] as [(String, String)]).compactMap { pattern, template in
      (try? NSRegularExpression(pattern: pattern)).map { ($0, template) }
    }

  /// Masks common sensitive patterns. Best-effort only; never assume the result is fully clean.
  static func redact(_ input: String) -> String {
    var text =
      input.utf16.count > maxUTF16 ? String(input.prefix(maxUTF16)) + " [TRUNCATED]" : input
    for (regex, template) in rules {
      text = regex.stringByReplacingMatches(
        in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template)
    }
    return text
  }
}
